-- DASHBOARD 1: EXECUTIVE DASHBOARD
-- KPI: Revenue, Profit, Orders, AOV, Growth % MoM

-- KPI cards
select
    sum(revenue) as total_revenue,
    sum(profit)  as total_profit,
    sum(orders)  as total_orders,
    round(sum(revenue)::numeric / nullif(sum(orders),0), 0) as avg_order_value
from warehouse_mart.mart_sales_summary;

-- Revenue theo tháng + growth % MoM
with monthly as (
    select date_trunc('month', date_day) as month, sum(revenue) as revenue, sum(profit) as profit
    from warehouse_mart.mart_sales_summary
    group by 1
)
select
    month,
    revenue,
    profit,
    round((revenue - lag(revenue) over (order by month)) / nullif(lag(revenue) over (order by month),0) * 100, 1) as revenue_growth_pct
from monthly
order by month;
