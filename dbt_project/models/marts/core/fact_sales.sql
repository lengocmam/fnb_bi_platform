{{
    config(
        materialized='incremental',
        unique_key='sales_line_id',
        incremental_strategy='merge',
        on_schema_change='append_new_columns',
        indexes=[
            {'columns': ['date_key']},
            {'columns': ['store_id']},
            {'columns': ['product_id']},
            {'columns': ['customer_id']},
        ]
    )
}}

with sales as (
    select * from {{ ref('int_sales_deduped') }}
    {% if is_incremental() %}
    -- chỉ xử lý dữ liệu mới hơn lần load gần nhất (watermark trên sale_datetime),
    -- lùi lại 1 ngày để bắt các bản ghi đến trễ (late-arriving data)
    where sale_datetime > (select coalesce(max(sale_datetime), '1900-01-01'::timestamp) - interval '1 day' from {{ this }})
    {% endif %}
),
product as (
    select product_id, cost from {{ ref('stg_product') }}
)

select
    {{ dbt_utils.generate_surrogate_key(['s.invoice_id', 's.product_id', 's.sale_datetime']) }} as sales_line_id,
    s.invoice_id,
    to_char(s.sale_date, 'YYYYMMDD')::int                 as date_key,
    s.store_id,
    s.customer_id,
    s.product_id,
    s.quantity,
    s.unit_price,
    s.discount_pct,
    s.revenue,
    round(s.quantity * p.cost, 0)                          as total_cost,
    round(s.revenue - (s.quantity * p.cost), 0)             as profit,
    s.sale_datetime,
    extract(hour from s.sale_datetime)::int                 as sale_hour,
    (current_timestamp at time zone 'utc')::timestamp        as _loaded_at
from sales s
left join product p on s.product_id = p.product_id
