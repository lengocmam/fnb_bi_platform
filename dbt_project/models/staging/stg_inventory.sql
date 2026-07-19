select
    trim(store_id)    as store_id,
    trim(product_id)  as product_id,
    stock_date,
    received_qty,
    sold_qty,
    remaining_qty
from {{ source('staging', 'stg_inventory') }}
