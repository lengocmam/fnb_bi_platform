"""
FNB BI Platform - ELT Orchestration DAG
=========================================
Ghi chú kiến trúc:
- n8n phù hợp cho low-code integration (đọc GSheet, gọi API bên thứ 3, webhook).
- Khi pipeline đã ổn định và cần production-grade orchestration (retry có backoff,
  SLA monitoring, alerting, backfill theo ngày, dependency giữa các task rõ ràng,
  lineage trong 1 chỗ), Airflow là lựa chọn chuẩn hơn ở quy mô senior/enterprise.
- Task "extract" ở đây vẫn có thể trigger n8n webhook thay vì làm trực tiếp,
  giữ n8n cho phần low-code, Airflow cho phần orchestration + observability.
"""
from datetime import datetime, timedelta

from airflow import DAG
from airflow.operators.python import PythonOperator
from airflow.operators.bash import BashOperator
from airflow.utils.trigger_rule import TriggerRule
from airflow.providers.slack.operators.slack_webhook import SlackWebhookOperator


def alert_slack_on_failure(context):
    """Callback gửi cảnh báo Slack khi bất kỳ task nào fail."""
    task_instance = context["task_instance"]
    SlackWebhookOperator(
        task_id="slack_alert",
        slack_webhook_conn_id="slack_alerts",
        message=(
            f":red_circle: *FNB BI Pipeline FAILED*\n"
            f"Task: `{task_instance.task_id}`\n"
            f"DAG: `{task_instance.dag_id}`\n"
            f"Log: {task_instance.log_url}"
        ),
    ).execute(context=context)


default_args = {
    "owner": "data-engineering",
    "retries": 3,
    "retry_delay": timedelta(minutes=5),
    "retry_exponential_backoff": True,
    "max_retry_delay": timedelta(minutes=30),
    "on_failure_callback": alert_slack_on_failure,
    "sla": timedelta(hours=2),  # cảnh báo nếu pipeline chạy quá 2h (SLA doanh nghiệp)
}

with DAG(
    dag_id="fnb_bi_elt_pipeline",
    description="Extract (n8n) -> Load Staging -> dbt Transform -> Snapshot -> Test -> Notify",
    default_args=default_args,
    schedule_interval="0 2 * * *",  # 2h sáng hàng ngày, ngoài giờ cao điểm cửa hàng
    start_date=datetime(2026, 1, 1),
    catchup=False,  # không backfill tự động, tránh chạy dồn dập khi deploy lần đầu
    max_active_runs=1,  # tránh 2 lần chạy đè lên nhau nếu lần trước bị chậm
    tags=["fnb", "elt", "production"],
) as dag:

    trigger_n8n_extract = BashOperator(
        task_id="trigger_n8n_extract_workflow",
        bash_command=(
            "curl -sf -X POST https://n8n.internal/webhook/fnb-extract "
            "-H 'Authorization: Bearer $N8N_API_TOKEN' "
            "--fail-with-body"
        ),
    )

    dbt_deps = BashOperator(
        task_id="dbt_deps",
        bash_command="cd /opt/dbt_project && dbt deps",
    )

    dbt_source_freshness = BashOperator(
        task_id="dbt_source_freshness",
        bash_command="cd /opt/dbt_project && dbt source freshness",
    )

    dbt_snapshot = BashOperator(
        task_id="dbt_snapshot_scd2",
        bash_command="cd /opt/dbt_project && dbt snapshot",
    )

    dbt_run = BashOperator(
        task_id="dbt_run_incremental",
        # Slim CI production: chỉ chạy model thay đổi + downstream, dựa trên state của lần chạy trước
        bash_command=(
            "cd /opt/dbt_project && "
            "dbt run --select 'state:modified+' --state ./prod_manifest || dbt run"
        ),
    )

    dbt_test = BashOperator(
        task_id="dbt_test",
        bash_command="cd /opt/dbt_project && dbt test",
    )

    dbt_docs_generate = BashOperator(
        task_id="dbt_docs_generate",
        bash_command="cd /opt/dbt_project && dbt docs generate",
    )

    notify_success = SlackWebhookOperator(
        task_id="notify_slack_success",
        slack_webhook_conn_id="slack_alerts",
        message=":white_check_mark: FNB BI Pipeline hoàn tất — warehouse & data mart đã cập nhật.",
        trigger_rule=TriggerRule.ALL_SUCCESS,
    )

    (
        trigger_n8n_extract
        >> dbt_deps
        >> dbt_source_freshness
        >> dbt_snapshot
        >> dbt_run
        >> dbt_test
        >> dbt_docs_generate
        >> notify_success
    )
