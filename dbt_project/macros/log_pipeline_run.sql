{% macro log_pipeline_run() %}
{#
    Observability: ghi lại mỗi lần chạy dbt (thành công/thất bại, số model, thời gian chạy)
    vào bảng audit. Production thật nên đẩy thông tin này sang hệ thống monitoring
    (Datadog, Grafana, hoặc đơn giản là Slack webhook khi failure) thay vì chỉ lưu trong DB.
#}
{% if execute %}
    {% set create_audit_table %}
        create schema if not exists audit;
        create table if not exists audit.pipeline_run_log (
            invocation_id   text,
            run_started_at  timestamp,
            run_finished_at timestamp,
            total_models    int,
            success_count   int,
            error_count     int,
            status          text
        );
    {% endset %}
    {% do run_query(create_audit_table) %}

    {% set success_count = results | selectattr("status", "in", ["success", "pass", "no-op"]) | list | length %}
    {% set error_count = results | rejectattr("status", "in", ["success", "pass", "no-op"]) | list | length %}
    {% set overall_status = 'SUCCESS' if error_count == 0 else 'FAILED' %}

    {% set insert_log %}
        insert into audit.pipeline_run_log
        values (
            '{{ invocation_id }}',
            '{{ run_started_at }}',
            current_timestamp,
            {{ results | length }},
            {{ success_count }},
            {{ error_count }},
            '{{ overall_status }}'
        );
    {% endset %}
    {% do run_query(insert_log) %}

    {% if error_count > 0 %}
        {% do log("⚠️  Pipeline finished with " ~ error_count ~ " error(s). Xem xét gửi cảnh báo Slack/PagerDuty.", info=True) %}
    {% endif %}
{% endif %}
{% endmacro %}
