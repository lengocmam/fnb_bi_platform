-- Business logic invariant: lợi nhuận không thể lớn hơn doanh thu (cost luôn >= 0).
-- Nếu vi phạm => bug trong công thức tính profit hoặc dữ liệu cost bị sai (âm, null bị coalesce sai...).
select
    sales_line_id, revenue, profit, total_cost
from {{ ref('fact_sales') }}
where profit > revenue
   or total_cost < 0
