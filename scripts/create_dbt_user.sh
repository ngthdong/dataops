#!/usr/bin/env bash
# Create the SQL login dbt uses (DBT_SQLSERVER_USER / DBT_SQLSERVER_PASSWORD
# from .env) with db_owner on AdventureWorks2014. Idempotent.
#
#   set -a; . ./.env; set +a
#   docker compose exec -T -e DBT_SQLSERVER_USER -e DBT_SQLSERVER_PASSWORD \
#     sqlserver bash -s < scripts/create_dbt_user.sh
set -euo pipefail
: "${DBT_SQLSERVER_USER:?set DBT_SQLSERVER_USER}"
: "${DBT_SQLSERVER_PASSWORD:?set DBT_SQLSERVER_PASSWORD}"
: "${MSSQL_SA_PASSWORD:?run inside the sqlserver container}"
DATABASE="${DBT_SQLSERVER_DATABASE:-AdventureWorks2014}"
SQLCMD=/opt/mssql-tools/bin/sqlcmd
[ -x "$SQLCMD" ] || SQLCMD=/opt/mssql-tools18/bin/sqlcmd

"$SQLCMD" -S localhost -U sa -P "$MSSQL_SA_PASSWORD" -C -b -v \
  DBT_USER="$DBT_SQLSERVER_USER" DBT_PASSWORD="$DBT_SQLSERVER_PASSWORD" DB="$DATABASE" -Q "
IF SUSER_ID('\$(DBT_USER)') IS NULL
    CREATE LOGIN [\$(DBT_USER)] WITH PASSWORD = '\$(DBT_PASSWORD)', CHECK_POLICY = OFF;
USE [\$(DB)];
IF USER_ID('\$(DBT_USER)') IS NULL
    CREATE USER [\$(DBT_USER)] FOR LOGIN [\$(DBT_USER)];
ALTER ROLE db_owner ADD MEMBER [\$(DBT_USER)];
PRINT 'dbt login ready';"
