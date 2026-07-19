select
    p.product_id,
    p.product_name,
    p.category,
    sum(f.quantity)  as quantity_sold,
    sum(f.revenue)   as revenue,
    sum(f.profit)    as profit,
    count(distinct f.invoice_id) as orders,
    max(f.sale_datetime) as last_sold_at,
    (current_date - max(f.sale_datetime)::date) as days_since_last_sale
from {{ ref('fact_sales') }} f
join {{ ref('dim_product') }} p on f.product_id = p.product_id
group by 1,2,3
