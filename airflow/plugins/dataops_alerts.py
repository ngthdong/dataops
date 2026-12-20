"""Pipeline notifications for the DataOps DAGs.

Every alert is written to the Airflow task log. When the SLACK_WEBHOOK_URL
environment variable is set (see .env.example), the same message is posted to
Slack through an incoming webhook. A failing webhook never fails the task.

The callbacks follow Airflow's callback signature: ``callback(context)``.
"""

from __future__ import annotations

import json
import logging
import os
import urllib.error
import urllib.request
from typing import Any, Mapping

log = logging.getLogger(__name__)

SLACK_TIMEOUT_SECONDS = 10

STATUS_EMOJI = {
    "failed": ":red_circle:",
    "success": ":large_green_circle:",
    "warning": ":warning:",
    "retry": ":large_orange_circle:",
}


def send_alert(title: str, lines: list[str], status: str = "failed") -> bool:
    """Log an alert and post it to Slack when a webhook is configured.

    Returns True when the message was delivered to Slack.
    """
    environment = os.getenv("AIRFLOW_ENV", "dev")
    header = f"{STATUS_EMOJI.get(status, '')} [{environment}] {title}".strip()
    text = "\n".join([header, *lines])
    if status == "success":
        log.info("ALERT %s", text)
    else:
        log.warning("ALERT %s", text)

    webhook = os.getenv("SLACK_WEBHOOK_URL", "").strip()
    if not webhook:
        log.info("SLACK_WEBHOOK_URL not set - alert only written to the task log")
        return False

    request = urllib.request.Request(
        webhook,
        data=json.dumps({"text": text}).encode("utf-8"),
        headers={"Content-Type": "application/json"},
        method="POST",
    )
    try:
        with urllib.request.urlopen(request, timeout=SLACK_TIMEOUT_SECONDS) as response:
            delivered = 200 <= response.status < 300
    except (urllib.error.URLError, TimeoutError, ValueError) as exc:
        log.error("Could not deliver Slack alert: %s", exc)
        return False
    if not delivered:
        log.error("Slack webhook answered HTTP %s", response.status)
    return delivered


def _describe(context: Mapping[str, Any]) -> list[str]:
    task_instance = context.get("task_instance")
    dag_run = context.get("dag_run")
    lines = [
        f"DAG: {getattr(context.get('dag'), 'dag_id', '?')}",
        f"Run: {getattr(dag_run, 'run_id', '?')}",
    ]
    if task_instance is not None:
        lines += [
            f"Task: {task_instance.task_id} (try {task_instance.try_number - 1}"
            f"/{task_instance.max_tries + 1})",
            f"Log: {task_instance.log_url}",
        ]
    exception = context.get("exception")
    if exception is not None:
        lines.append(f"Error: {str(exception)[:500]}")
    return lines


def task_failure_callback(context: Mapping[str, Any]) -> None:
    """on_failure_callback for tasks: alert as soon as a task fails for good."""
    send_alert("dbt pipeline task FAILED", _describe(context), status="failed")


def task_retry_callback(context: Mapping[str, Any]) -> None:
    """on_retry_callback for tasks: informational alert before a retry."""
    send_alert("dbt pipeline task will be retried", _describe(context), status="retry")


def dag_success_callback(context: Mapping[str, Any]) -> None:
    """on_success_callback for the DAG run."""
    send_alert("dbt pipeline run succeeded", _describe(context), status="success")


def dag_failure_callback(context: Mapping[str, Any]) -> None:
    """on_failure_callback for the DAG run (fires once per failed run)."""
    lines = _describe(context)
    reason = context.get("reason")
    if reason:
        lines.append(f"Reason: {reason}")
    send_alert("dbt pipeline run FAILED", lines, status="failed")


def sla_miss_callback(dag, task_list, blocking_task_list, slas, blocking_tis) -> None:
    """sla_miss_callback for the DAG: a task did not finish within its SLA."""
    send_alert(
        "dbt pipeline SLA missed",
        [f"DAG: {dag.dag_id}", f"Tasks: {task_list}", f"Blocking: {blocking_task_list}"],
        status="warning",
    )
