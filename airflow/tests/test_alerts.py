"""Unit tests for plugins/dataops_alerts.py (no network needed)."""

import json
from http.server import BaseHTTPRequestHandler, HTTPServer
from threading import Thread

import dataops_alerts


def test_alert_without_webhook_is_logged_only(monkeypatch, caplog):
    monkeypatch.delenv("SLACK_WEBHOOK_URL", raising=False)
    assert dataops_alerts.send_alert("hello", ["line"]) is False
    assert "hello" in caplog.text


def test_alert_is_posted_to_webhook(monkeypatch):
    received = []

    class Handler(BaseHTTPRequestHandler):
        def do_POST(self):  # noqa: N802 (http.server API)
            length = int(self.headers["Content-Length"])
            received.append(json.loads(self.rfile.read(length)))
            self.send_response(200)
            self.end_headers()

        def log_message(self, *args):
            pass

    server = HTTPServer(("127.0.0.1", 0), Handler)
    Thread(target=server.handle_request, daemon=True).start()
    monkeypatch.setenv("SLACK_WEBHOOK_URL", f"http://127.0.0.1:{server.server_port}/hook")
    monkeypatch.setenv("AIRFLOW_ENV", "prod")

    assert dataops_alerts.send_alert("task failed", ["DAG: x"], status="failed") is True
    server.server_close()
    assert "[prod] task failed" in received[0]["text"]
    assert "DAG: x" in received[0]["text"]


def test_unreachable_webhook_never_raises(monkeypatch):
    monkeypatch.setenv("SLACK_WEBHOOK_URL", "http://127.0.0.1:9/unreachable")
    assert dataops_alerts.send_alert("x", []) is False
