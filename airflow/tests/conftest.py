"""Make the DAG folder and plugins importable for the DAG tests."""

import os
import sys
from pathlib import Path

AIRFLOW_DIR = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(AIRFLOW_DIR / "plugins"))
sys.path.insert(0, str(AIRFLOW_DIR / "dags"))

os.environ.setdefault("AIRFLOW__CORE__LOAD_EXAMPLES", "False")
os.environ.setdefault("AIRFLOW__CORE__UNIT_TEST_MODE", "True")
