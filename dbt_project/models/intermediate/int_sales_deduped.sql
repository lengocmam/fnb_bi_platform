-- POS/webhook trong thực tế hay gửi trùng sự kiện khi retry (network timeout, at-least-once delivery).
-- Dedupe theo natural key (invoice_id, product_id, sale_datetime) trước khi đưa vào fact,
-- giữ lại bản ghi có unit_price khác 0 gần nhất nếu có nhiều bản ghi trùng khoá.
with ranked as (
    select
        *,
        row_number() over (
            partition by invoice_id, product_id, sale_datetime
            order by revenue desc
        ) as rn
    from {{ ref('stg_sales') }}
)
select
    invoice_id, store_id, customer_id, product_id, product_name_clean,
    quantity, unit_price, discount_pct, sale_datetime, sale_date, revenue
from ranked
where rn = 1
