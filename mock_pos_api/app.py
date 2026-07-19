"""
Mock POS REST API — mô phỏng hệ thống POS thật trả dữ liệu qua JSON/API
(nhiều chuỗi F&B lớn dùng POS SaaS như KiotViet, Sapo... expose qua REST API dạng này).

Endpoint chính: GET /api/v1/sales?since=<ISO timestamp>&page=<n>
- Hỗ trợ pagination + incremental pull theo `since` (giống hệt cách production pull data
  incremental thay vì full dump mỗi lần) — đây chính là input thật cho watermark logic
  trong dbt incremental model ở tầng sau.
- Trả JSON theo chuẩn REST thường gặp: {data: [...], meta: {page, has_more}}

Chạy: uvicorn mock_pos_api.app:app --port 8000
"""
import json
import math
from datetime import datetime
from pathlib import Path
from typing import Optional

from fastapi import FastAPI, Query
from fastapi.responses import JSONResponse

app = FastAPI(title="Mock POS API", version="1.0.0")

DATA_PATH = Path(__file__).parent.parent / "data" / "sales.csv"
PAGE_SIZE = 500

_cache = None


def _load_sales():
    global _cache
    if _cache is None:
        import csv
        with open(DATA_PATH) as f:
            _cache = list(csv.DictReader(f))
    return _cache


@app.get("/api/v1/sales")
def get_sales(
    since: Optional[str] = Query(None, description="ISO timestamp, chỉ lấy đơn hàng sau thời điểm này (incremental pull)"),
    page: int = Query(1, ge=1),
):
    rows = _load_sales()

    if since:
        since_dt = datetime.fromisoformat(since)
        rows = [r for r in rows if datetime.fromisoformat(r["sale_datetime"]) > since_dt]

    total = len(rows)
    total_pages = max(1, math.ceil(total / PAGE_SIZE))
    start = (page - 1) * PAGE_SIZE
    page_rows = rows[start:start + PAGE_SIZE]

    return JSONResponse({
        "data": page_rows,
        "meta": {
            "page": page,
            "page_size": PAGE_SIZE,
            "total_records": total,
            "total_pages": total_pages,
            "has_more": page < total_pages,
        },
    })


@app.get("/api/v1/health")
def health():
    return {"status": "ok", "timestamp": datetime.utcnow().isoformat()}
