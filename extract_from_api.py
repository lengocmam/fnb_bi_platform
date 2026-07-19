"""
Extract layer thật: pull dữ liệu từ Mock POS REST API (JSON) theo kiểu incremental,
insert vào PostgreSQL staging. Đây chính là logic mà 1 node "HTTP Request" + "Postgres"
trong n8n sẽ làm — viết dưới dạng Python script để có thể chạy độc lập/test/CI,
n8n workflow tương ứng nằm ở `n8n_workflow_extract_api.json`.

Điểm senior ở đây:
- Pull incremental theo watermark (không kéo full dữ liệu mỗi lần) — đọc watermark
  từ chính bảng staging (MAX(sale_datetime)) thay vì hard-code.
- Xử lý pagination đúng chuẩn (theo has_more/total_pages từ response).
- Idempotent: dùng ON CONFLICT DO NOTHING nhờ có UNIQUE constraint tự nhiên ở staging
  (invoice_id, product_id, sale_datetime) — chạy lại nhiều lần không tạo dữ liệu trùng.
- Retry với backoff khi API lỗi tạm thời (network timeout, 5xx).
"""
import time
import logging
import httpx
import psycopg2
from psycopg2.extras import execute_values

logging.basicConfig(level=logging.INFO, format="%(asctime)s [%(levelname)s] %(message)s")
log = logging.getLogger("pos_api_ingestion")

API_BASE = "http://localhost:8000"
PG_DSN = "dbname=fnb_bi user=postgres password=postgres host=localhost"

MAX_RETRIES = 3
BACKOFF_SECONDS = 2


def get_watermark(conn) -> str:
    """Lấy timestamp lớn nhất đã ingest, dùng làm mốc `since` cho lần pull tiếp theo."""
    with conn.cursor() as cur:
        cur.execute("select coalesce(max(sale_datetime), '1900-01-01'::timestamp)::text from staging.stg_sales_api")
        return cur.fetchone()[0]


def fetch_page(since: str, page: int) -> dict:
    for attempt in range(1, MAX_RETRIES + 1):
        try:
            resp = httpx.get(
                f"{API_BASE}/api/v1/sales",
                params={"since": since, "page": page},
                timeout=10.0,
            )
            resp.raise_for_status()
            return resp.json()
        except (httpx.HTTPError, httpx.TimeoutException) as e:
            log.warning(f"API call thất bại (attempt {attempt}/{MAX_RETRIES}): {e}")
            if attempt == MAX_RETRIES:
                raise
            time.sleep(BACKOFF_SECONDS * attempt)  # backoff tuyến tính


def ensure_staging_table(conn):
    with conn.cursor() as cur:
        cur.execute("""
            create table if not exists staging.stg_sales_api (
                invoice_id       text,
                store_id         text,
                customer_id      text,
                product_id       text,
                product_name_raw text,
                quantity         int,
                unit_price       numeric,
                discount_pct     numeric,
                sale_datetime    timestamp,
                _ingested_at     timestamp default current_timestamp,
                constraint uq_sales_api unique (invoice_id, product_id, sale_datetime)
            );
        """)
    conn.commit()


def load_page(conn, rows: list) -> int:
    if not rows:
        return 0
    values = [
        (
            r["invoice_id"], r["store_id"], r["customer_id"] or None, r["product_id"],
            r["product_name_raw"], int(r["quantity"]), float(r["unit_price"]),
            float(r["discount_pct"]), r["sale_datetime"],
        )
        for r in rows
    ]
    with conn.cursor() as cur:
        execute_values(cur, """
            insert into staging.stg_sales_api
                (invoice_id, store_id, customer_id, product_id, product_name_raw,
                 quantity, unit_price, discount_pct, sale_datetime)
            values %s
            on conflict (invoice_id, product_id, sale_datetime) do nothing
        """, values)
    conn.commit()
    return len(values)


def run():
    conn = psycopg2.connect(PG_DSN)
    ensure_staging_table(conn)

    since = get_watermark(conn)
    log.info(f"Bắt đầu pull incremental từ watermark: {since}")

    page = 1
    total_loaded = 0
    while True:
        payload = fetch_page(since, page)
        n = load_page(conn, payload["data"])
        total_loaded += n
        log.info(f"Page {page}/{payload['meta']['total_pages']}: nạp {n} dòng (total_records phía API: {payload['meta']['total_records']})")

        if not payload["meta"]["has_more"]:
            break
        page += 1

    log.info(f"Hoàn tất. Tổng số dòng mới nạp vào staging.stg_sales_api: {total_loaded}")
    conn.close()
    return total_loaded


if __name__ == "__main__":
    run()
