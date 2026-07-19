-- DASHBOARD 2: STORE PERFORMANCE
select
    store_name,
    province,
    sum(revenue) as revenue,
    sum(profit)  as profit,
    sum(orders)  as orders,
    round(sum(profit)::numeric / nullif(sum(revenue),0) * 100, 1) as profit_margin_pct
from warehouse_mart.mart_sales_summary
group by 1,2
order by revenue desc;

-- Business Q2: Chi nhánh nào hoạt động kém? (so sánh tháng gần nhất vs tháng trước)
with monthly_store as (
    select store_id, store_name, date_trunc('month', date_day) as month, sum(revenue) as revenue
    from warehouse_mart.mart_sales_summary
    group by 1,2,3
),
ranked as (
    select *,
        lag(revenue) over (partition by store_id order by month) as prev_month_revenue
    from monthly_store
)
select
    store_name, month, revenue, prev_month_revenue,
    round((revenue - prev_month_revenue) / nullif(prev_month_revenue,0) * 100, 1) as mom_change_pct
from ranked
where prev_month_revenue is not null
order by mom_change_pct asc
limit 10;
