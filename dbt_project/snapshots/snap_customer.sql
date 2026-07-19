{% snapshot snap_customer %}

{{
    config(
      target_schema='snapshots',
      unique_key='customer_id',
      strategy='check',
      check_cols=['member_level', 'province', 'customer_name'],
      invalidate_hard_deletes=True,
    )
}}

-- Snapshot trực tiếp trên bảng nguồn (staging), KHÔNG snapshot trên model đã transform,
-- để bắt được thay đổi ngay từ nguồn (member_level upgrade, đổi khu vực sinh sống...).
-- Chạy `dbt snapshot` theo lịch (vd: mỗi ngày) để có lịch sử SCD2 đầy đủ phục vụ:
--   - Phân tích "khách hàng lên hạng VIP vào thời điểm nào"
--   - Point-in-time analysis: doanh thu tại thời điểm khách còn hạng Bronze vs sau khi lên Gold
select
    customer_id,
    customer_name,
    gender,
    birthday,
    province,
    member_level,
    signup_date
from {{ source('staging', 'stg_customer') }}

{% endsnapshot %}
