-- ============================================================
-- ROLE-BASED ACCESS CONTROL: tách quyền giữa Data Engineer / BI Analyst / Metabase
-- Nguyên tắc least privilege: ai không cần thấy PII thì không được cấp quyền,
-- thay vì "mọi người đều super admin" (lỗi governance phổ biến nhất ở SME).
-- ============================================================

-- Role cho Metabase / BI Analyst: chỉ đọc được data mart đã tổng hợp + view đã mask PII,
-- KHÔNG được đọc trực tiếp schema `warehouse` (nơi có dim_customer với tên thật, ngày sinh thật)
-- và càng không được đọc `staging` (dữ liệu thô, có thể còn PII chưa xử lý).
create role bi_readonly with login password 'change_me_in_prod';
grant usage on schema warehouse_mart to bi_readonly;
grant usage on schema warehouse_mart_safe to bi_readonly;
grant select on all tables in schema warehouse_mart to bi_readonly;
grant select on all tables in schema warehouse_mart_safe to bi_readonly;
alter default privileges in schema warehouse_mart grant select on tables to bi_readonly;
alter default privileges in schema warehouse_mart_safe grant select on tables to bi_readonly;

-- Role riêng cho đội CSKH/xử lý khiếu nại: được xem dim_customer gốc (có tên thật)
-- nhưng vẫn KHÔNG được đọc bảng fact_sales chi tiết hay staging thô.
create role customer_support with login password 'change_me_in_prod';
grant usage on schema warehouse_warehouse to customer_support;
grant select on warehouse_warehouse.dim_customer to customer_support;

-- Role cho dbt/pipeline: full quyền trên toàn bộ schema để build (đã có sẵn = user postgres ở demo này,
-- production nên tách riêng user `dbt_pipeline` thay vì dùng superuser).
comment on role bi_readonly is 'BI Analyst / Metabase - chỉ đọc data mart đã tổng hợp + PII đã mask';
comment on role customer_support is 'CSKH - đọc được dim_customer gốc để tra cứu, không đọc fact_sales/staging';
