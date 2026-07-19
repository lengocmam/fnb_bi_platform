with base as (
    select
        f.customer_id,
        count(distinct f.invoice_id)                        as frequency,
        sum(f.revenue)                                       as monetary,
        max(f.sale_datetime)::date                            as last_purchase_date,
        (current_date - max(f.sale_datetime)::date)           as recency_days
    from {{ ref('fact_sales') }} f
    where f.customer_id != 'WALK_IN'
    group by 1
),
scored as (
    select
        *,
        ntile(5) over (order by recency_days desc) as r_score,   -- ít ngày hơn = điểm cao hơn
        ntile(5) over (order by frequency asc)      as f_score,
        ntile(5) over (order by monetary asc)       as m_score
    from base
)
select
    c.customer_id,
    c.customer_name,
    c.gender,
    c.province,
    c.member_level,
    s.frequency,
    s.monetary,
    s.last_purchase_date,
    s.recency_days,
    (s.r_score + s.f_score + s.m_score)              as rfm_score,
    case
        when (s.r_score + s.f_score + s.m_score) >= 12 then 'VIP'
        when (s.r_score + s.f_score + s.m_score) >= 9  then 'Regular'
        when s.recency_days > 90                        then 'Lost'
        else 'Potential'
    end as customer_segment
from scored s
join {{ ref('dim_customer') }} c on s.customer_id = c.customer_id
