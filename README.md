# F&B Business Intelligence Platform
### End-to-End Data Warehouse for F&B Chain — Modern Data Stack (n8n/Airflow → PostgreSQL → dbt → Metabase)

Đây là project đã được xây dựng và **chạy thành công** trong môi trường demo: PostgreSQL 16 thật,
dbt 1.12 thật, dữ liệu giả lập 45.000+ dòng bán hàng cho chuỗi 20 cửa hàng / 143 SKU / 100.000 khách hàng.
Tất cả code trong repo này là code thật, đã build và test pass — không phải pseudo-code.

## 0. Senior-level engineering practices (chi tiết đầy đủ ở `CHANGELOG.md`)

Khác với bản intern-level ban đầu (full-refresh mỗi lần chạy, không test đối soát, không lịch sử
thay đổi dữ liệu), phiên bản này đã nâng cấp:

| Hạng mục | Thực hiện |
|---|---|
| **Incremental loading** | `fact_sales` merge theo watermark, có buffer bắt late-arriving data — đo thật: **3.7x nhanh hơn** full-refresh ở 275k dòng (`PERFORMANCE.md`) |
| **Idempotency** | Layer `intermediate` dedupe duplicate event từ POS trước khi vào fact |
| **SCD Type 2** | `dbt snapshot` theo dõi lịch sử member_level khách hàng — đã test thực tế bằng cách đổi hạng 1 khách và verify `dbt_valid_from/to` |
| **Data Contracts** | `fact_sales` khoá cứng schema, build fail ngay nếu đổi tên/kiểu cột ngoài kiểm soát |
| **Data quality** | 27 test tự động + 1 dbt unit test (test logic độc lập DB), gồm 3 test đối soát/nghiệp vụ tự viết |
| **Observability** | Audit log tự động mọi lần chạy pipeline (`audit.pipeline_run_log`) |
| **Lineage & docs** | `exposures.yml` nối warehouse → 5 dashboard thật, `dbt docs generate` chạy được |
| **CI/CD** | GitHub Actions: lint SQL (sqlfluff) + Slim CI (`state:modified+`) + docs generate |
| **Orchestration** | Airflow DAG production-grade (retry backoff, SLA, Slack alert) thay vì chỉ cron đơn giản |
| **API/JSON ingestion** | Mock POS REST API (FastAPI) + script pull incremental/idempotent thật — đúng yêu cầu JD |
| **Data governance / PII** | Mask PII (`dim_customer_masked`) + role-based access control, verify thực nghiệm bằng `permission denied` |
| **Performance tuning** | Số liệu `EXPLAIN ANALYZE` thật (seq scan vs index scan), không chỉ lý thuyết |
| **Scale test** | 270k dòng sales (từ khuyến nghị gốc 100k-500k), pipeline build sạch 22.3s |
| **Git workflow** | 12 commit có ý nghĩa theo Conventional Commits, không phải "initial commit" duy nhất |

---

## 0.1 Cấu trúc thư mục

```
data_generator.py          -> sinh dữ liệu giả lập (270k dòng sales, POS/ERP/CRM/GSheet)
requirements.txt            -> thư viện cần cho data_generator.py
data/                      -> 6 file CSV nguồn (raw)
sql/01_create_staging.sql  -> DDL schema staging trong Postgres
sql/02_setup_roles.sql      -> Role-based access control (PII governance)
mock_pos_api/app.py         -> Mock POS REST API (FastAPI, JSON, pagination)
extract_from_api.py         -> Ingestion script: pull API incremental + idempotent + retry
dbt_project/               -> dbt project: staging -> intermediate -> star schema -> data mart
  ├─ models/staging/         (view, clean data)
  ├─ models/intermediate/    (dedupe POS events)
  ├─ models/marts/core/      (dim_*, fact_sales - incremental, contract enforced, unit test)
  ├─ models/marts/analytics/ (5 data mart + exposures.yml)
  ├─ models/marts/governance/ (dim_customer_masked - PII masking)
  ├─ snapshots/               (SCD Type 2 - snap_customer)
  ├─ macros/                  (log_pipeline_run, safe_divide, mask_pii)
  └─ tests/                   (3 reconciliation/business-logic test)
dashboards/                -> 8 file .sql sẵn dùng để cắm vào Metabase / BI tool bất kỳ
dashboards/screenshots/     -> ảnh chụp 5 dashboard, render từ số liệu thật trong warehouse
docker-compose.yml          -> deploy Postgres + n8n + Metabase 1 lệnh ở máy local
n8n_workflow_extract.json   -> workflow n8n mẫu (Extract low-code)
dags/fnb_bi_elt_dag.py      -> Airflow DAG production (orchestration + alerting)
.github/workflows/dbt_ci.yml -> CI: lint + Slim CI build + docs generate
.sqlfluff                    -> config lint SQL
PERFORMANCE.md               -> số liệu EXPLAIN ANALYZE thật + scale test
CHANGELOG.md                 -> nhật ký nâng cấp junior -> senior (3 vòng)
.git/                         -> 12 commit có ý nghĩa, xem bằng `git log --oneline`
```

---

## 1. Kiến trúc

```
   POS CSV   ERP CSV   CRM CSV   Google Sheet
       \        |         |          /
        \       |         |         /
              n8n Workflow (Extract)
                     │
                     ▼
          PostgreSQL — schema `staging`
          (stg_sales, stg_customer, stg_product,
           stg_employee, stg_inventory, stg_store)
                     │
                     ▼
                    dbt
        (clean, dedupe, standardize, calculate)
                     │
                     ▼
     Data Warehouse — schema `warehouse` (Star Schema)

              DimDate
                 │
  DimStore ---- FactSales ---- DimProduct
                 │
            DimCustomer
                 │
           DimEmployee
                     │
                     ▼
       Data Mart — schema `mart` (5 mart phục vụ dashboard)
                     │
                     ▼
              Metabase Dashboard
```

Trong môi trường demo này, bước "Extract" được mô phỏng bằng `psql \copy` (tương đương n8n
đọc CSV/API rồi ghi thẳng vào Postgres staging — về bản chất là cùng một hành động: lấy dữ
liệu thô, không transform, đổ vào staging). Ở môi trường thật bạn thay bước này bằng n8n
workflow (HTTP Request node đọc POS API, Google Sheets node đọc GSheet, Postgres node ghi
staging) chạy theo lịch (cron) hoặc trigger.

## 2. Star Schema đã triển khai (schema `warehouse`)

| Bảng | Loại | Ghi chú |
|---|---|---|
| `dim_date` | Dimension | date spine 2024-2025, có year/quarter/month/is_weekend |
| `dim_store` | Dimension | 20 cửa hàng |
| `dim_product` | Dimension | 143 SKU, có tính sẵn margin_pct |
| `dim_customer` | Dimension | 100.000 khách + 1 dòng `WALK_IN` cho khách vãng lai |
| `dim_employee` | Dimension | 120 nhân viên |
| `fact_sales` | **Fact** | 45.139 dòng, grain = 1 dòng sản phẩm / 1 hoá đơn, có revenue/cost/profit |

## 3. Data Mart (schema `mart`) — map trực tiếp vào 5 dashboard

| Mart | Phục vụ Dashboard |
|---|---|
| `mart_sales_summary` | Executive Dashboard, Store Performance |
| `mart_product_summary` | Product Analytics |
| `mart_customer_summary` | Customer Dashboard (đã tính sẵn **RFM Score** + segment VIP/Regular/Potential/Lost) |
| `mart_inventory_summary` | Inventory Dashboard (đã tính sẵn days_of_inventory, stock_status) |
| `mart_employee_performance` | Top nhân viên theo doanh thu |

## 3.1 Dashboard thực tế (render từ đúng số liệu trong warehouse)

> Ảnh dưới đây là mockup dựng bằng HTML/Chart.js, style theo Metabase, nhưng **toàn bộ số liệu
> hiển thị là số liệu thật** query trực tiếp từ `warehouse_mart.*` sau khi `dbt build` — không
> phải số ngẫu nhiên/placeholder. Khi cắm vào Metabase thật (`docker compose up -d` → import
> `dashboards/*.sql`), giao diện sẽ tương đương, chỉ khác theme của Metabase phiên bản đang dùng.

**Dashboard 1 — Executive:** doanh thu 28.06 tỷ ₫, lợi nhuận 12.44 tỷ ₫ toàn kỳ 2024-2025, xu hướng theo tháng, phân khúc khách theo RFM.
![Executive Dashboard](dashboards/screenshots/01_executive_dashboard.png)

**Dashboard 2 — Store Performance:** xếp hạng 20 cửa hàng, phát hiện tự động cửa hàng giảm doanh thu MoM.
![Store Performance Dashboard](dashboards/screenshots/02_store_performance.png)

**Dashboard 3 — Product Analytics:** top sản phẩm bán chạy + đề xuất loại bỏ khỏi menu (dựa trên percentile doanh thu + ngày không bán).
![Product Analytics Dashboard](dashboards/screenshots/03_product_analytics.png)

**Dashboard 4 — Customer (RFM):** phân khúc VIP/Regular/Lost tự động, CLV theo hạng thành viên, danh sách khách VIP để chăm sóc.
![Customer Dashboard](dashboards/screenshots/04_customer_dashboard.png)

**Dashboard 5 — Inventory:** tình trạng tồn kho theo store x SKU, cảnh báo sắp hết hàng theo `days_of_inventory`.
![Inventory Dashboard](dashboards/screenshots/05_inventory_dashboard.png)

## 4. Data cleaning đã xử lý trong dbt (bước Transform)

- Chuẩn hoá tên sản phẩm bị nhập bẩn từ POS (khoảng trắng thừa, hoa/thường lẫn lộn) → `initcap(trim(...))`
- Xử lý khách vãng lai (`customer_id` null) → gán `WALK_IN` thay vì loại bỏ dòng
- Tính `revenue = quantity * unit_price * (1 - discount_pct)` ngay ở staging
- Tính `profit = revenue - quantity * cost` ở fact_sales
- 13 data test (`unique`, `not_null`, `relationships`) đảm bảo khoá chính không trùng, khoá ngoại không mồ côi

## 5. 8 bài toán business đã giải sẵn (file trong `dashboards/`)

1. `03_product_analytics.sql` — Món nào nên loại bỏ khỏi menu (revenue thấp + 30 ngày không bán)
2. `02_store_performance.sql` — Chi nhánh nào hoạt động kém (so sánh MoM)
3. `06_peak_hour_heatmap.sql` — Giờ nào đông khách nhất (heatmap hour x day-of-week)
4. `04_customer_dashboard.sql` — RFM Analysis, phân khúc khách VIP/Regular/Potential/Lost
5. `05_inventory_dashboard.sql` — Dự báo hết hàng (days_of_inventory)
6. `07_top_employees.sql` — Top nhân viên theo doanh thu
7. Khuyến mãi hiệu quả — thêm cột `is_promotion` vào fact nếu có dữ liệu campaign thật, so sánh revenue before/after
8. `08_market_basket_analysis.sql` — Market Basket Analysis (association rule, confidence %)

## 6. Cách chạy lại từ đầu

```bash
# 1. Sinh dữ liệu
python3 data_generator.py

# 2. Tạo staging schema + load CSV
psql -d fnb_bi -f sql/01_create_staging.sql
psql -d fnb_bi -c "\copy staging.stg_sales FROM 'data/sales.csv' WITH (FORMAT csv, HEADER true)"
# ... tương tự cho các bảng còn lại

# 3. Chạy dbt (transform + build star schema + data mart + test)
cd dbt_project
dbt build

# 4. Kết nối Metabase vào Postgres (schema `mart`), tạo dashboard từ các câu query trong dashboards/
```

## 7. Đưa lên môi trường thật với Docker (n8n + Postgres + Metabase)

File `docker-compose.yml` trong repo đã sẵn sàng dùng (không phải tham khảo nữa):

```bash
docker compose up -d
# Postgres tự chạy sql/01_create_staging.sql qua docker-entrypoint-initdb.d
psql -h localhost -U postgres -d fnb_bi -c "\copy staging.stg_sales FROM 'data/sales.csv' WITH (FORMAT csv, HEADER true)"
cd dbt_project && dbt build
```

- n8n: http://localhost:5678 — import sẵn `n8n_workflow_extract.json` (Workflows → Import from File)
  để có ngay workflow: Schedule Trigger → đọc CSV/Google Sheets → insert vào Postgres staging →
  chạy `dbt build`.
- Metabase: http://localhost:3000 — Add database → PostgreSQL → host `postgres`, db `fnb_bi`,
  rồi tạo dashboard bằng các câu SQL trong `dashboards/`.

## 8. Cách trình bày khi phỏng vấn

**Bối cảnh:** Chuỗi F&B có dữ liệu từ POS, ERP, CRM và Google Sheets nhưng phân tán, tên sản
phẩm không đồng nhất, dashboard chậm — ban lãnh đạo không biết doanh thu hôm nay, chi nhánh
nào lỗ, món nào bán chạy, khách VIP là ai.

**Giải pháp:** Pipeline ELT với n8n đưa dữ liệu thô vào PostgreSQL staging, dbt làm sạch và
xây Data Warehouse theo Star Schema (1 fact + 5 dimension), sau đó tạo 5 Data Mart phục vụ
trực tiếp Metabase dashboard.

**Kết quả:** Dashboard theo dõi doanh thu/lợi nhuận/hiệu suất cửa hàng/hành vi khách hàng/tồn
kho gần real-time; RFM segmentation tự động phân loại khách VIP; market basket analysis đề
xuất combo bán chéo; 13 automated data test đảm bảo chất lượng dữ liệu.

**Bài học:** Modern Data Stack, thiết kế Star Schema, viết dbt model + test, tối ưu SQL, xây
dashboard phục vụ ra quyết định kinh doanh.
