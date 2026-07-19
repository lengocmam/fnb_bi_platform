-- Business Q8: Market Basket Analysis - các cặp sản phẩm hay mua cùng nhau
-- Confidence(A -> B) = P(B trong giỏ hàng | A trong giỏ hàng)
with basket as (
    select invoice_id, array_agg(distinct p.product_name order by p.product_name) as items
    from warehouse_warehouse.fact_sales f
    join warehouse_warehouse.dim_product p on f.product_id = p.product_id
    group by invoice_id
    having count(distinct p.product_id) >= 2
),
pairs as (
    select
        b.invoice_id,
        least(a.item, c.item)    as product_a,
        greatest(a.item, c.item) as product_b
    from basket b,
         lateral unnest(b.items) as a(item),
         lateral unnest(b.items) as c(item)
    where a.item < c.item
),
pair_counts as (
    select product_a, product_b, count(*) as co_occurrence
    from pairs
    group by 1,2
),
item_counts as (
    select p.product_name, count(distinct f.invoice_id) as n_invoices
    from warehouse_warehouse.fact_sales f
    join warehouse_warehouse.dim_product p on f.product_id = p.product_id
    group by 1
)
select
    pc.product_a,
    pc.product_b,
    pc.co_occurrence,
    round(pc.co_occurrence::numeric / nullif(ic.n_invoices,0) * 100, 1) as confidence_pct
from pair_counts pc
join item_counts ic on pc.product_a = ic.product_name
where pc.co_occurrence >= 5
order by pc.co_occurrence desc
limit 20;
