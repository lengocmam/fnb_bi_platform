select
    employee_id,
    employee_name,
    store_id,
    position,
    hire_date
from {{ ref('stg_employee') }}
