with daily_sales as (
    select product_id, store_id, avg(quantity) as avg_daily_sales
    from {{ ref('fact_sales') }}
    group by 1,2
)
select
    i.store_id,
    st.store_name,
    i.product_id,
    p.product_name,
    i.remaining_qty,
    coalesce(ds.avg_daily_sales, 0)                                            as avg_daily_sales,
    case when coalesce(ds.avg_daily_sales,0) > 0
         then round(i.remaining_qty / ds.avg_daily_sales, 1)
         else null end                                                          as days_of_inventory,
    case
        when i.remaining_qty = 0 then 'Out of Stock'
        when coalesce(ds.avg_daily_sales,0) > 0 and i.remaining_qty / ds.avg_daily_sales <= 3 then 'Near Out of Stock'
        when coalesce(ds.avg_daily_sales,0) = 0 and i.remaining_qty > 0 then 'Dead Stock'
        else 'Healthy'
    end as stock_status,
    round(i.remaining_qty * p.cost, 0) as inventory_value
from {{ ref('stg_inventory') }} i
join {{ ref('dim_store') }} st on i.store_id = st.store_id
join {{ ref('dim_product') }} p on i.product_id = p.product_id
left join daily_sales ds on i.product_id = ds.product_id and i.store_id = ds.store_id
