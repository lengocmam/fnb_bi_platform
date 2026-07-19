-- Clean dữ liệu POS: chuẩn hoá tên sản phẩm (khoảng trắng thừa, hoa/thường),
-- xử lý khách vãng lai (null customer_id), tính doanh thu từng dòng hoá đơn
select
    trim(invoice_id)                                   as invoice_id,
    trim(store_id)                                      as store_id,
    coalesce(trim(customer_id), 'WALK_IN')               as customer_id,
    trim(product_id)                                     as product_id,
    initcap(trim(product_name_raw))                      as product_name_clean,
    quantity,
    unit_price,
    coalesce(discount_pct, 0)                             as discount_pct,
    sale_datetime,
    sale_datetime::date                                   as sale_date,
    round(quantity * unit_price * (1 - coalesce(discount_pct, 0)), 0) as revenue
from {{ source('staging', 'stg_sales') }}
where quantity > 0
  and unit_price > 0
