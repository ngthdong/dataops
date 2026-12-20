"""
### dbt_transform - AdventureWorks medallion pipeline

Runs the dbt project layer by layer and stops at the first data-quality gate
that fails, so bad data never reaches the gold marts.

```
start
 -> pre_checks.check_dbt_connection -> pre_checks.install_dbt_packages
 -> source_quality.check_source_freshness -> source_quality.test_raw_sources
 -> bronze.run -> bronze.test
 -> silver.run -> silver.test
 -> gold.run   -> gold.test
 -> data_quality_checks            (singular business-rule tests)
 -> refresh_monitoring_models, generate_docs
 -> end
```

**Schedule**: daily at 02:00 UTC, no catch-up, one run at a time.

**Error handling**
- `run` tasks retry 2 times with exponential back-off (transient SQL errors).
- `test` tasks do not retry: a failed data test is not transient.
- Every task has an execution timeout; the DAG has a 1-hour SLA per task.
- Failures, retries, SLA misses and DAG results go to `plugins/dataops_alerts.py`
  (task log + Slack when `SLACK_WEBHOOK_URL` is set).

**Source freshness**: stale sources raise a warning alert. They fail the run
only when `FRESHNESS_ENFORCE=true` (AdventureWorks is a static 2014 sample).

**Parameters** (Trigger DAG w/ config): `target` (`dev`/`prod`),
`full_refresh` (rebuild tables from scratch).

Every dbt command records its results in `<env>audit.dbt_run_results`
(see the Grafana dashboard on http://localhost:3000).
"""

from __future__ import annotations

import json
import os
import subprocess
from collections import Counter
from datetime import datetime, timedelta
from pathlib import Path

from airflow import DAG
from airflow.exceptions import AirflowException
from airflow.models.param import Param
from airflow.operators.bash import BashOperator
from airflow.operators.empty import EmptyOperator
from airflow.operators.python import PythonOperator
from airflow.utils.task_group import TaskGroup
from dataops_alerts import (
    dag_failure_callback,
    dag_success_callback,
    send_alert,
    sla_miss_callback,
    task_failure_callback,
    task_retry_callback,
)

DBT_PROJECT_DIR = os.getenv("DBT_PROJECT_DIR", "/opt/airflow/dbt")
# Airflow keeps its compiled artefacts and logs outside the shared project
# folder so it never fights with the dbt container over file ownership.
DBT_TARGET_PATH = "/tmp/dbt_target"
DBT_LOG_PATH = "/tmp/dbt_logs"
AIRFLOW_TARGETS = ["dev", "prod"]
# DBT_TARGET may hold a target Airflow does not offer (e.g. "ci" in GitHub
# Actions); fall back to dev instead of failing the DAG import.
DEFAULT_TARGET = os.getenv("DBT_TARGET", "dev")
if DEFAULT_TARGET not in AIRFLOW_TARGETS:
    DEFAULT_TARGET = "dev"
LAYERS = ("bronze", "silver", "gold")

DBT_ENV = {
    "DBT_PROFILES_DIR": os.getenv("DBT_PROFILES_DIR", DBT_PROJECT_DIR),
    "DBT_TRIGGERED_BY": "airflow",
    "GIT_SHA": os.getenv("GIT_SHA", "airflow"),
}


def dbt_command(command: str, artefacts: bool = True) -> str:
    """Build a dbt shell command for the target chosen in the DAG params.

    artefacts=False for commands that do not accept --target-path (dbt debug).
    """
    paths = f" --target-path {DBT_TARGET_PATH}" if artefacts else ""
    return (
        f"cd {DBT_PROJECT_DIR} && dbt {command} "
        "--target {{ params.target }}"
        f"{paths} --log-path {DBT_LOG_PATH}"
    )


def check_source_freshness(**context) -> dict:
    """Run `dbt source freshness`, alert on stale sources, enforce if configured."""
    target = context["params"]["target"]
    output = Path(DBT_TARGET_PATH) / "sources.json"
    output.unlink(missing_ok=True)
    process = subprocess.run(
        [
            "dbt",
            "source",
            "freshness",
            "--target",
            target,
            "--target-path",
            DBT_TARGET_PATH,
            "--log-path",
            DBT_LOG_PATH,
            "--output",
            str(output),
        ],
        cwd=DBT_PROJECT_DIR,
        env={**os.environ, **DBT_ENV},
        capture_output=True,
        text=True,
        check=False,
    )
    print(process.stdout)
    if not output.exists():
        raise AirflowException(f"dbt source freshness produced no results:\n{process.stderr[-2000:]}")

    results = json.loads(output.read_text())["results"]
    summary = Counter(result["status"] for result in results)
    broken = [r["unique_id"] for r in results if r["status"] == "runtime error"]
    stale = [r["unique_id"] for r in results if r["status"] == "error"]
    late = [r["unique_id"] for r in results if r["status"] == "warn"]
    print(f"Freshness summary: {dict(summary)}")

    if broken:
        raise AirflowException(f"Freshness query failed for: {broken}")
    if stale or late:
        enforce = os.getenv("FRESHNESS_ENFORCE", "false").lower() == "true"
        send_alert(
            "Stale source data detected",
            [f"error_after exceeded: {stale}", f"warn_after exceeded: {late}", f"enforced: {enforce}"],
            status="failed" if enforce and stale else "warning",
        )
        if enforce and stale:
            raise AirflowException(f"Sources older than their error_after threshold: {stale}")
    return dict(summary)


default_args = {
    "owner": "data-engineering",
    "depends_on_past": False,
    "retries": 2,
    "retry_delay": timedelta(minutes=2),
    "retry_exponential_backoff": True,
    "max_retry_delay": timedelta(minutes=10),
    "execution_timeout": timedelta(minutes=30),
    "sla": timedelta(hours=1),
    "email_on_failure": bool(os.getenv("ALERT_EMAIL")),
    "email_on_retry": False,
    "email": [os.getenv("ALERT_EMAIL")] if os.getenv("ALERT_EMAIL") else [],
    "on_failure_callback": task_failure_callback,
    "on_retry_callback": task_retry_callback,
    "env": DBT_ENV,
    "append_env": True,
}

with DAG(
    dag_id="dbt_transform",
    description="AdventureWorks bronze -> silver -> gold dbt pipeline with data-quality gates",
    default_args=default_args,
    start_date=datetime(2024, 1, 1),
    schedule="0 2 * * *",
    catchup=False,
    max_active_runs=1,  # never run two dbt jobs at once against the same database
    dagrun_timeout=timedelta(hours=2),
    on_success_callback=dag_success_callback,
    on_failure_callback=dag_failure_callback,
    sla_miss_callback=sla_miss_callback,
    params={
        "target": Param(
            DEFAULT_TARGET,
            type="string",
            enum=AIRFLOW_TARGETS,
            description="dbt target / environment to build",
        ),
        "full_refresh": Param(False, type="boolean", description="Rebuild all tables from scratch"),
    },
    render_template_as_native_obj=False,
    tags=["dbt", "sqlserver", "dataops"],
    doc_md=__doc__,
) as dag:
    start = EmptyOperator(task_id="start")
    end = EmptyOperator(task_id="end")

    with TaskGroup("pre_checks", tooltip="Connection and dependencies") as pre_checks:
        check_connection = BashOperator(
            task_id="check_dbt_connection",
            bash_command=dbt_command("debug --connection", artefacts=False),
            doc_md="Fails fast when SQL Server is unreachable or credentials are wrong.",
        )
        install_packages = BashOperator(
            task_id="install_dbt_packages",
            # Only reach the package hub when packages are missing.
            bash_command=(
                f"cd {DBT_PROJECT_DIR} && "
                "if [ -d dbt_packages/dbt_utils ]; then echo 'dbt packages already installed'; "
                "else dbt deps; fi"
            ),
        )
        check_connection >> install_packages

    with TaskGroup("source_quality", tooltip="Freshness and raw-data tests") as source_quality:
        freshness = PythonOperator(
            task_id="check_source_freshness",
            python_callable=check_source_freshness,
            retries=0,
        )
        raw_tests = BashOperator(
            task_id="test_raw_sources",
            bash_command=dbt_command("test --select source:*"),
            retries=0,
            doc_md="unique / not_null tests on the primary keys of the raw tables.",
        )
        freshness >> raw_tests

    previous = source_quality
    for layer in LAYERS:
        with TaskGroup(layer, tooltip=f"Build and test the {layer} layer") as layer_group:
            run = BashOperator(
                task_id="run",
                bash_command=dbt_command(
                    f"run --select tag:{layer}" "{{ ' --full-refresh' if params.full_refresh else '' }}"
                ),
            )
            test = BashOperator(
                task_id="test",
                # buildable: tests of this layer, including those that also
                # reference upstream layers, but none that need later layers.
                bash_command=dbt_command(f"test --select tag:{layer} --indirect-selection buildable"),
                retries=0,
            )
            run >> test
        previous >> layer_group
        previous = layer_group

    data_quality = BashOperator(
        task_id="data_quality_checks",
        bash_command=dbt_command("test --select test_type:singular"),
        retries=0,
        doc_md="Business-rule tests across layers (order totals, date order, segments, ...).",
    )

    monitoring = BashOperator(
        task_id="refresh_monitoring_models",
        bash_command=dbt_command("run --select tag:monitoring"),
    )

    docs = BashOperator(
        task_id="generate_docs",
        bash_command=dbt_command("docs generate"),
        retries=1,
    )

    start >> pre_checks >> source_quality
    previous >> data_quality >> [monitoring, docs] >> end
