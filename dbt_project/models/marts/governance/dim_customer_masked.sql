-- Governance layer: view "an toàn" để cắm vào Metabase cho role BI Analyst thông thường.
-- Analyst xem được segment/hành vi khách hàng (phục vụ ra quyết định) nhưng KHÔNG thấy được
-- tên thật, ngày sinh chính xác - giảm rủi ro rò rỉ PII khi dashboard được share rộng rãi
-- (export CSV, screenshot, thêm user mới vào Metabase...).
-- Role có nhu cầu điều tra cụ thể 1 khách hàng (CSKH, xử lý khiếu nại) vẫn dùng
-- warehouse.dim_customer gốc, hiện chỉ cấp quyền cho role riêng (xem sql/02_setup_roles.sql).
{{ config(materialized='view', schema='mart_safe') }}

select
    customer_id,
    {{ mask_pii('customer_name') }}   as customer_name_masked,
    gender,
    date_trunc('year', birthday)::date as birth_year_only,   -- chỉ giữ năm sinh, đủ để phân tích theo độ tuổi
    province,
    member_level,
    signup_date
from {{ ref('dim_customer') }}
