# Changelog

## v2.0.0 — Senior-level upgrade
### Added
- **Incremental models**: `fact_sales` chuyển từ full-refresh sang `materialized='incremental'`,
  merge theo `sales_line_id`, watermark trên `sale_datetime` với buffer 1 ngày để bắt late-arriving data.
- **Intermediate layer** (`models/intermediate/`): `int_sales_deduped` xử lý duplicate event từ POS
  (retry/at-least-once delivery) trước khi vào fact table.
- **dbt Snapshots (SCD Type 2)**: `snap_customer` theo dõi lịch sử thay đổi member_level/province,
  phục vụ point-in-time analysis. Đã test thực tế: verify đúng dbt_valid_from/dbt_valid_to khi khách đổi hạng.
- **Data Contracts** (`contract: enforced: true`) trên `fact_sales` — khoá cứng tên cột + kiểu dữ liệu,
  build sẽ fail ngay nếu có ai đổi schema không kiểm soát.
- **3 reconciliation / business-logic test mới**:
  - `assert_fact_sales_row_reconciliation` — đối soát số dòng staging vs fact, phát hiện data loss
  - `assert_profit_not_exceed_revenue` — invariant nghiệp vụ
  - `assert_invoice_single_store` — phát hiện lỗi join làm trộn dữ liệu giữa các cửa hàng
- **dbt_utils** package (cài qua git vì môi trường demo chặn hub.getdbt.com) — dùng
  `generate_surrogate_key`, `accepted_range` thay vì hard-code md5/CHECK constraint tay.
- **Source freshness** khai báo trên `stg_sales` (warn 24h / error 48h).
- **Audit logging**: macro `log_pipeline_run()` chạy ở `on-run-end`, tự động ghi mọi lần
  `dbt run` vào `audit.pipeline_run_log` (invocation_id, số model, success/error count).
- **Exposures** (`_exposures.yml`) — khai báo 5 dashboard Metabase là downstream consumer,
  để `dbt docs generate` vẽ lineage đầy đủ từ nguồn đến dashboard, kèm data owner.
- **CI/CD**: `.github/workflows/dbt_ci.yml` — lint SQL bằng sqlfluff, `dbt build --select
  state:modified+` (Slim CI, chỉ chạy phần bị ảnh hưởng), `dbt docs generate` tự động.
- **Airflow DAG** (`dags/fnb_bi_elt_dag.py`) thay thế n8n cron đơn giản cho phần orchestration
  production: retry với exponential backoff, SLA 2h, Slack alert khi fail, `max_active_runs=1`
  tránh chạy đè, tách rõ trigger n8n (Extract/low-code) khỏi Airflow (orchestration/observability).
- Macro tiện ích `safe_divide()` tránh lặp code chia-cho-0 ở nhiều model.

### Changed
- `dbt_project.yml`: thêm schema riêng cho `intermediate` layer, đăng ký hook `on-run-end`.

### Known trade-offs (ghi rõ để review, không giấu)
- Bảng `mart_employee_performance` gán nhân viên vào hoá đơn bằng hash(invoice_id) vì dữ liệu
  POS demo không có employee_id gắn theo hoá đơn — ghi rõ trong comment SQL, production cần
  employee_id thật từ POS.
- Source freshness sẽ báo STALE trong môi trường demo vì dữ liệu cố định 2024-2025 trong khi
  ngày hiện tại đã qua mốc đó — đây là bằng chứng cơ chế hoạt động đúng, không phải bug.
- Airflow DAG là **code tham khảo chuẩn production** (đã kiểm tra cú pháp Python hợp lệ) nhưng
  chưa chạy trên Airflow thật vì sandbox này không cài Airflow server.

## v1.0.0 — Bản đầu (junior/intern level)
- Star schema cơ bản, 5 data mart, 8 dashboard SQL, load dữ liệu full-refresh mỗi lần chạy.
