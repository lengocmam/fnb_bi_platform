-- Reconciliation test: đảm bảo pipeline không làm rơi rớt dữ liệu.
-- Sau khi dedupe, số dòng fact_sales phải khớp với số dòng staging sau khi loại trùng lặp.
-- Nếu lệch => có bug ở tầng transform (join sai làm nhân bản dòng, filter sai làm mất dòng...).
with staging_deduped_count as (
    select count(*) as cnt from {{ ref('int_sales_deduped') }}
),
fact_count as (
    select count(*) as cnt from {{ ref('fact_sales') }}
)
select
    s.cnt as staging_count,
    f.cnt as fact_count,
    s.cnt - f.cnt as row_diff
from staging_deduped_count s, fact_count f
where s.cnt != f.cnt
