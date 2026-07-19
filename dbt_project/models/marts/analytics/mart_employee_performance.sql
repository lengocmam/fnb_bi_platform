-- Ghi chú: dữ liệu POS gốc không có employee_id trên từng hoá đơn (hạn chế thường gặp thực tế).
-- Ở đây gán mỗi hoá đơn cho 1 nhân viên cùng cửa hàng bằng hash(invoice_id) để demo mart,
-- khi có employee_id thật từ POS chỉ cần thay bước join này.
with employees_ranked as (
    select
        employee_id, employee_name, store_id, position,
        row_number() over (partition by store_id order by employee_id) as rn,
        count(*) over (partition by store_id) as n_employees
    from {{ ref('dim_employee') }}
),
invoice_assignment as (
    select distinct
        f.invoice_id,
        f.store_id,
        (abs(hashtext(f.invoice_id)) % nullif(er.n_employees,0)) + 1 as assigned_rn
    from {{ ref('fact_sales') }} f
    join (select store_id, max(n_employees) as n_employees from employees_ranked group by store_id) er
        on f.store_id = er.store_id
),
invoice_employee as (
    select ia.invoice_id, ia.store_id, er.employee_id, er.employee_name
    from invoice_assignment ia
    join employees_ranked er on ia.store_id = er.store_id and ia.assigned_rn = er.rn
)

select
    ie.employee_id,
    ie.employee_name,
    ie.store_id,
    count(distinct f.invoice_id) as orders,
    sum(f.revenue)               as revenue,
    round(sum(f.revenue) / nullif(count(distinct f.invoice_id),0), 0) as avg_bill
from {{ ref('fact_sales') }} f
join invoice_employee ie on f.invoice_id = ie.invoice_id
group by 1,2,3
