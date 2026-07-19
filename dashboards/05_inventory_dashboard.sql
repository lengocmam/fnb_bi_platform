-- DASHBOARD 5: INVENTORY DASHBOARD

select stock_status, count(*) as n_skus, sum(inventory_value) as total_value
from warehouse_mart.mart_inventory_summary
group by 1;

-- Sản phẩm sắp hết hàng, cần nhập thêm gấp
select store_name, product_name, remaining_qty, avg_daily_sales, days_of_inventory
from warehouse_mart.mart_inventory_summary
where stock_status = 'Near Out of Stock'
order by days_of_inventory asc;

-- Dead stock (không bán được nhưng vẫn tồn kho -> vốn bị chôn)
select store_name, product_name, remaining_qty, inventory_value
from warehouse_mart.mart_inventory_summary
where stock_status = 'Dead Stock'
order by inventory_value desc
limit 20;
