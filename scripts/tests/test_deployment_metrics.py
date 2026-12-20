"""Unit tests for scripts/deployment_metrics.py (synthetic workflow runs)."""

import json
import subprocess
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))

import deployment_metrics as dm  # noqa: E402


def run(i: int, conclusion: str, branch: str = "main", minutes: int = 5) -> dict:
    start = f"2026-01-{i:02d}T10:00:00Z"
    return {
        "created_at": start,
        "run_started_at": start,
        "updated_at": f"2026-01-{i:02d}T10:{minutes:02d}:00Z",
        "conclusion": conclusion,
        "head_sha": f"{i:040d}",
        "head_branch": branch,
        "event": "push",
        "html_url": f"https://example.invalid/runs/{i}",
    }


def test_success_rate_and_duration():
    s = dm.summarise([run(1, "success"), run(2, "failure"), run(3, "success"), run(4, "success")])
    assert s["deployments"] == 4
    assert s["successes"] == 3
    assert s["failures"] == 1
    assert s["success_rate_pct"] == 75.0
    assert s["avg_duration_s"] == 300
    assert s["currently_failing"] is False


def test_mttr_failure_to_next_success():
    # failure on day 2 10:00 -> success on day 3, finished 10:05 = 24h05m
    s = dm.summarise([run(1, "success"), run(2, "failure"), run(3, "success")])
    assert s["mttr_minutes"] == round((24 * 60 + 5), 1)


def test_currently_failing_and_ignores_in_progress():
    runs = [run(1, "success"), run(2, "failure"), {**run(3, "success"), "conclusion": None}]
    s = dm.summarise(runs)
    assert s["deployments"] == 2
    assert s["currently_failing"] is True
    assert s["mttr_minutes"] is None


def test_cli_offline_report(tmp_path):
    runs = [
        run(1, "success"),
        run(2, "failure", "develop"),
        run(3, "success", "develop"),
        run(4, "success", "feature/x"),
    ]
    data = tmp_path / "runs.json"
    data.write_text(json.dumps({"workflow_runs": runs}))
    out = tmp_path / "report.md"
    script = Path(__file__).resolve().parents[1] / "deployment_metrics.py"
    result = subprocess.run(
        [sys.executable, str(script), "--input", str(data), "--output", str(out), "--min-success-rate", "50"],
        capture_output=True,
        text=True,
    )
    assert result.returncode == 0, result.stderr
    report = out.read_text()
    assert "| production | 1 | 100.0%" in report
    assert "| development | 2 | 50.0%" in report
    assert "feature" not in report


def test_cli_fails_below_min_success_rate(tmp_path):
    data = tmp_path / "runs.json"
    data.write_text(json.dumps([run(1, "failure"), run(2, "success")]))
    script = Path(__file__).resolve().parents[1] / "deployment_metrics.py"
    result = subprocess.run(
        [sys.executable, str(script), "--input", str(data), "--min-success-rate", "90"], capture_output=True
    )
    assert result.returncode == 1
