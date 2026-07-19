select
    customer_id,
    customer_name,
    gender,
    birthday,
    age,
    province,
    member_level,
    signup_date
from {{ ref('stg_customer') }}

union all

select
    'WALK_IN'   as customer_id,
    'Khách vãng lai' as customer_name,
    null as gender,
    null as birthday,
    null as age,
    null as province,
    'Non-member' as member_level,
    null as signup_date
