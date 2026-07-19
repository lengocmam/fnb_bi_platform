select
    product_id,
    product_name,
    category,
    brand,
    cost,
    price,
    round(price - cost, 0) as unit_margin,
    round((price - cost) / nullif(price,0) * 100, 1) as margin_pct
from {{ ref('stg_product') }}
