with date_spine as (
    select generate_series('2024-01-01'::date, '2026-12-31'::date, interval '1 day')::date as date_day
)
select
    to_char(date_day, 'YYYYMMDD')::int as date_key,
    date_day,
    extract(year from date_day)::int          as year,
    extract(quarter from date_day)::int        as quarter,
    extract(month from date_day)::int          as month,
    to_char(date_day, 'Month')                  as month_name,
    extract(day from date_day)::int             as day,
    extract(dow from date_day)::int             as day_of_week,
    to_char(date_day, 'Day')                     as day_name,
    case when extract(dow from date_day) in (0,6) then true else false end as is_weekend
from date_spine
