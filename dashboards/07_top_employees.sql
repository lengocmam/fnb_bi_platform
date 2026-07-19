-- Business Q6: Top nhân viên theo doanh thu, số đơn, hoá đơn trung bình
select employee_name, store_id, orders, revenue, avg_bill
from warehouse_mart.mart_employee_performance
order by revenue desc
limit 20;
