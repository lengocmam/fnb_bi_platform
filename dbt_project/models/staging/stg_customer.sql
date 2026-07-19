select
    trim(customer_id)              as customer_id,
    initcap(trim(customer_name))   as customer_name,
    trim(gender)                   as gender,
    birthday,
    date_part('year', age(current_date, birthday))::int as age,
    trim(province)                 as province,
    trim(member_level)             as member_level,
    signup_date
from {{ source('staging', 'stg_customer') }}
where customer_id is not null
