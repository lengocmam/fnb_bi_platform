select
    trim(employee_id)   as employee_id,
    initcap(trim(employee_name)) as employee_name,
    trim(store_id)       as store_id,
    trim(position)       as position,
    hire_date
from {{ source('staging', 'stg_employee') }}
