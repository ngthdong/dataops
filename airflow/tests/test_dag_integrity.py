"""DAG integrity tests: the DAG imports, is wired correctly and is resilient.

Run inside the Airflow container:
    docker compose exec airflow-scheduler pytest -q /opt/airflow/tests
or in CI (see .github/workflows/ci.yml).
"""

from datetime import timedelta
from pathlib import Path

import pytest
from airflow.models import DagBag

DAG_FOLDER = Path(__file__).resolve().parents[1] / "dags"
DAG_ID = "dbt_transform"


@pytest.fixture(scope="session")
def dagbag():
    return DagBag(dag_folder=str(DAG_FOLDER), include_examples=False)


@pytest.fixture(scope="session")
def dag(dagbag):
    return dagbag.get_dag(DAG_ID)


def test_no_import_errors(dagbag):
    assert dagbag.import_errors == {}, f"DAG import errors: {dagbag.import_errors}"


def test_dag_is_loaded(dag):
    assert dag is not None
    assert dag.doc_md, "DAG must be documented (doc_md)"


def test_schedule_and_concurrency(dag):
    assert dag.schedule_interval == "0 2 * * *"
    assert dag.catchup is False
    assert dag.max_active_runs == 1


def test_layers_run_in_order(dag):
    def downstream(task_id):
        return dag.get_task(task_id).get_flat_relative_ids(upstream=False)

    assert "bronze.run" in downstream("source_quality.test_raw_sources")
    assert "silver.run" in downstream("bronze.test")
    assert "gold.run" in downstream("silver.test")
    assert "data_quality_checks" in downstream("gold.test")
    assert "end" in downstream("data_quality_checks")


@pytest.mark.parametrize("layer", ["bronze", "silver", "gold"])
def test_each_layer_is_tested_after_it_is_built(dag, layer):
    run = dag.get_task(f"{layer}.run")
    test = dag.get_task(f"{layer}.test")
    assert test.task_id in run.downstream_task_ids
    assert f"tag:{layer}" in run.bash_command
    assert f"tag:{layer}" in test.bash_command


def test_error_handling(dag):
    for task in dag.tasks:
        assert task.on_failure_callback is not None, f"{task.task_id} has no failure alert"
        assert task.execution_timeout is not None, f"{task.task_id} has no timeout"
    assert dag.get_task("bronze.run").retries == 2
    assert dag.get_task("bronze.run").retry_exponential_backoff is True
    assert dag.get_task("gold.test").retries == 0, "data tests must not be retried"
    assert dag.on_failure_callback is not None
    assert dag.dagrun_timeout == timedelta(hours=2)


def test_dbt_commands_use_selected_target(dag):
    for task in dag.tasks:
        command = getattr(task, "bash_command", "")
        if " dbt " in command and "dbt deps" not in command:  # deps has no target
            assert "--target {{ params.target }}" in command, task.task_id


def test_no_cycles(dag):
    from airflow.utils.dag_cycle_tester import check_cycle

    check_cycle(dag)
