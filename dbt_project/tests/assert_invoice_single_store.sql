-- Invariant: 1 invoice_id chỉ được phát sinh tại 1 store_id duy nhất.
-- Nếu 1 invoice xuất hiện ở nhiều store => lỗi nghiêm trọng trong staging/dedup logic.
select invoice_id, count(distinct store_id) as n_stores
from {{ ref('fact_sales') }}
group by invoice_id
having count(distinct store_id) > 1
