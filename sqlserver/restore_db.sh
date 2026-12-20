#!/bin/bash
# Restore AdventureWorks2014 inside the sqlserver container (one-off, manual):
#   docker compose exec sqlserver bash /tmp/restore_db.sh
# The SA password comes from the container environment (MSSQL_SA_PASSWORD,
# set from SQLSERVER_SA_PASSWORD in .env) - never hardcode it here.
set -euo pipefail

: "${MSSQL_SA_PASSWORD:?MSSQL_SA_PASSWORD is not set}"
SQLCMD=/opt/mssql-tools/bin/sqlcmd

# Wait for SQL Server to accept connections (max ~60s)
for _ in $(seq 1 30); do
  if "$SQLCMD" -S localhost -U sa -P "$MSSQL_SA_PASSWORD" -Q "SELECT 1" >/dev/null 2>&1; then break; fi
  sleep 2
done

exists=$("$SQLCMD" -S localhost -U sa -P "$MSSQL_SA_PASSWORD" -h -1 -W \
  -Q "SET NOCOUNT ON; SELECT COUNT(*) FROM sys.databases WHERE name = 'AdventureWorks2014'")
if [ "${exists//[[:space:]]/}" = "1" ]; then
  echo "AdventureWorks2014 already exists - nothing to do."
  exit 0
fi

"$SQLCMD" -S localhost -U sa -P "$MSSQL_SA_PASSWORD" -Q "RESTORE DATABASE AdventureWorks2014 FROM DISK = '/tmp/AdventureWorks2014.bak' WITH MOVE 'AdventureWorks2014_Data' TO '/var/opt/mssql/data/AdventureWorks2014.mdf', MOVE 'AdventureWorks2014_Log' TO '/var/opt/mssql/data/AdventureWorks2014_log.ldf'"
