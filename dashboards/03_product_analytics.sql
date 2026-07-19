-- DASHBOARD 3: PRODUCT ANALYTICS
-- Top 20 sản phẩm bán chạy
select product_name, category, revenue, quantity_sold, profit
from warehouse_mart.mart_product_summary
order by revenue desc
limit 20;

-- Doanh thu / lợi nhuận theo category
select category, sum(revenue) as revenue, sum(profit) as profit
from warehouse_mart.mart_product_summary
group by 1
order by revenue desc;

-- Business Q1: Món nào nên loại bỏ khỏi menu?
-- Điều kiện: doanh thu thấp (dưới 25th percentile) + không bán trong 30 ngày gần đây
with ranked as (
    select *,
        percent_rank() over (order by revenue) as revenue_pctile
    from warehouse_mart.mart_product_summary
)
select product_name, category, revenue, profit, days_since_last_sale
from ranked
where revenue_pctile <= 0.25
  and days_since_last_sale >= 30
order by revenue asc;
