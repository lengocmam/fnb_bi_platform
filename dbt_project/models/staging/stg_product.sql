select
    trim(product_id)             as product_id,
    initcap(trim(product_name))  as product_name,
    initcap(trim(category))      as category,
    trim(brand)                  as brand,
    round(cost, 0)                as cost,
    round(price, 0)               as price
from {{ source('staging', 'stg_product') }}
where product_id is not null
