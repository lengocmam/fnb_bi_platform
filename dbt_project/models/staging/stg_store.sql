select
    trim(store_id)   as store_id,
    trim(store_name) as store_name,
    trim(province)   as province,
    open_date
from {{ source('staging', 'stg_store') }}
