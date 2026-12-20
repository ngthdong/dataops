#!/usr/bin/env python3
"""Wait for SQL Server and restore AdventureWorks2014 from a .bak file.

Used by the CI/CD workflows against a throw-away SQL Server service
container. The .bak file must already be inside the SQL Server container
(the workflow copies it with `docker cp`).

  python scripts/ci/restore_adventureworks.py --backup /var/opt/mssql/backup/AdventureWorks2014.bak
"""

from __future__ import annotations

import argparse
import os
import sys
import time

import pyodbc


def connect(host: str, port: str, user: str, password: str) -> pyodbc.Connection:
    driver = os.getenv("DBT_SQLSERVER_DRIVER", "ODBC Driver 18 for SQL Server")
    return pyodbc.connect(
        f"DRIVER={{{driver}}};SERVER={host},{port};DATABASE=master;UID={user};PWD={password};"
        "Encrypt=no;TrustServerCertificate=yes;",
        autocommit=True,
        timeout=10,
    )


def wait_for_server(args: argparse.Namespace) -> pyodbc.Connection:
    deadline = time.monotonic() + args.timeout
    while True:
        try:
            connection = connect(args.host, args.port, args.user, args.password)
            connection.cursor().execute("SELECT 1").fetchall()
            print("SQL Server is ready")
            return connection
        except pyodbc.Error as exc:
            if time.monotonic() > deadline:
                raise SystemExit(f"SQL Server not ready after {args.timeout}s: {exc}") from exc
            print("waiting for SQL Server ...")
            time.sleep(3)


def main() -> int:
    parser = argparse.ArgumentParser(
        description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter
    )
    parser.add_argument(
        "--backup", required=True, help="path of the .bak file inside the SQL Server container"
    )
    parser.add_argument("--database", default="AdventureWorks2014")
    parser.add_argument("--host", default=os.getenv("DBT_SQLSERVER_HOST", "localhost"))
    parser.add_argument("--port", default=os.getenv("DBT_SQLSERVER_PORT", "1433"))
    parser.add_argument("--user", default=os.getenv("DBT_SQLSERVER_USER", "sa"))
    parser.add_argument("--password", default=os.getenv("DBT_SQLSERVER_PASSWORD"))
    parser.add_argument("--timeout", type=int, default=180)
    args = parser.parse_args()
    if not args.password:
        parser.error("--password or DBT_SQLSERVER_PASSWORD is required")

    cursor = wait_for_server(args).cursor()
    if cursor.execute("SELECT DB_ID(?)", args.database).fetchone()[0] is not None:
        print(f"{args.database} already exists - nothing to restore")
        return 0

    files = cursor.execute(f"RESTORE FILELISTONLY FROM DISK = N'{args.backup}'").fetchall()
    data_dir, ext = "/var/opt/mssql/data", ("mdf", "ldf")
    moves = ", ".join(
        f"MOVE N'{f.LogicalName}' TO N'{data_dir}/{args.database}_{f.Type}{i}.{ext[f.Type == 'L']}'"
        for i, f in enumerate(files)
    )
    print(f"Restoring {args.database} from {args.backup} ({len(files)} files) ...")
    cursor.execute(
        f"RESTORE DATABASE [{args.database}] FROM DISK = N'{args.backup}' WITH {moves}, REPLACE, STATS = 25"
    )
    while cursor.nextset():  # drain the progress messages so the restore completes
        pass
    tables = cursor.execute(
        f"SELECT COUNT(*) FROM [{args.database}].INFORMATION_SCHEMA.TABLES WHERE TABLE_TYPE = 'BASE TABLE'"
    ).fetchone()[0]
    print(f"Restored {args.database}: {tables} tables")
    return 0 if tables > 0 else 1


if __name__ == "__main__":
    sys.exit(main())
