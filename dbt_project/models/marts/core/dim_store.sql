select
    store_id,
    store_name,
    province,
    open_date
from {{ ref('stg_store') }}
