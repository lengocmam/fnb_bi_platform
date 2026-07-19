{% macro mask_pii(column_name, mask_type='partial') %}
{#
    Che dữ liệu PII (Personally Identifiable Information) cho các role/consumer
    không cần thấy dữ liệu gốc (vd: BI analyst xem dashboard tổng hợp, không cần
    thấy tên/SĐT khách hàng cụ thể). Đáp ứng tinh thần GDPR/Nghị định 13/2023/NĐ-CP
    về bảo vệ dữ liệu cá nhân tại Việt Nam - "data minimization", chỉ lộ ra
    những gì thực sự cần cho mục đích sử dụng.

    mask_type:
      - 'partial': giữ vài ký tự đầu, che phần còn lại (vd: "Nguyễn Vă**" )
      - 'hash': hash toàn bộ, dùng khi chỉ cần join/group by, không cần đọc được giá trị gốc
#}
{% if mask_type == 'hash' %}
    md5({{ column_name }} || '{{ var("pii_salt", "change_me_in_prod") }}')
{% else %}
    case
        when {{ column_name }} is null then null
        when length({{ column_name }}) <= 2 then repeat('*', length({{ column_name }}))
        else left({{ column_name }}, 2) || repeat('*', greatest(length({{ column_name }}) - 2, 0))
    end
{% endif %}
{% endmacro %}
