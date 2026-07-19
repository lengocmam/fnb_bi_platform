-- DASHBOARD 4: CUSTOMER DASHBOARD (RFM Segmentation)

-- Phân bổ khách hàng theo segment
select customer_segment, count(*) as n_customers, sum(monetary) as total_spending
from warehouse_mart.mart_customer_summary
group by 1
order by total_spending desc;

-- Danh sách khách VIP để chăm sóc
select customer_name, province, member_level, frequency, monetary, recency_days
from warehouse_mart.mart_customer_summary
where customer_segment = 'VIP'
order by monetary desc
limit 50;

-- Customer Lifetime Value theo cấp thành viên
select member_level, count(*) n_customers, round(avg(monetary),0) as avg_clv
from warehouse_mart.mart_customer_summary
group by 1
order by avg_clv desc;
