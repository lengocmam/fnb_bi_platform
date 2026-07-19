-- Business Q3: Giờ nào đông khách nhất? (dùng cho heatmap Hour x DayOfWeek trên Metabase)
select
    extract(dow from sale_datetime)  as day_of_week,   -- 0 = Chủ nhật
    sale_hour,
    count(distinct invoice_id)        as orders,
    sum(revenue)                       as revenue
from warehouse_warehouse.fact_sales
group by 1,2
order by 1,2;
