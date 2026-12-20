"""Shared SQL Server connection helpers for the deployment scripts.

Connection settings come from the same environment variables as
dbt/profiles.yml, so a script always talks to the database dbt deploys to.
"""

from __future__ import annotations

import os

import pyodbc

ENVIRONMENTS = ("dev", "ci", "prod")


def schema_prefix(target: str) -> str:
    """Mirror of the env_schema_prefix() dbt macro: dev -> '', other -> '<target>_'."""
    return "" if target == "dev" else f"{target}_"


def _setting(target: str, name: str, default: str | None = None) -> str | None:
    if target == "prod":
        value = os.getenv(f"DBT_PROD_SQLSERVER_{name}")
        if value:
            return value
    return os.getenv(f"DBT_SQLSERVER_{name}", default)


def connect(target: str, database: str | None = None, autocommit: bool = True) -> pyodbc.Connection:
    """Open a connection to the database of the given dbt target."""
    if target not in ENVIRONMENTS:
        raise ValueError(f"Unknown target {target!r}; expected one of {ENVIRONMENTS}")
    user = _setting(target, "USER")
    password = _setting(target, "PASSWORD")
    if not user or not password:
        raise RuntimeError("DBT_SQLSERVER_USER and DBT_SQLSERVER_PASSWORD must be set")
    host = _setting(target, "HOST", "localhost")
    port = _setting(target, "PORT", "1433")
    driver = os.getenv("DBT_SQLSERVER_DRIVER", "ODBC Driver 18 for SQL Server")
    database = database or _setting(target, "DATABASE", "AdventureWorks2014")
    connection_string = (
        f"DRIVER={{{driver}}};SERVER={host},{port};DATABASE={database};"
        f"UID={user};PWD={password};Encrypt=no;TrustServerCertificate=yes;"
    )
    return pyodbc.connect(connection_string, autocommit=autocommit, timeout=30)
