select
    d.date_day,
    st.store_id,
    st.store_name,
    st.province,
    count(distinct f.invoice_id) as orders,
    sum(f.revenue)               as revenue,
    sum(f.profit)                as profit,
    round(sum(f.revenue) / nullif(count(distinct f.invoice_id), 0), 0) as avg_order_value
from {{ ref('fact_sales') }} f
join {{ ref('dim_date') }} d on f.date_key = d.date_key
join {{ ref('dim_store') }} st on f.store_id = st.store_id
group by 1,2,3,4
