# Troubleshooting Guide

## Error: "Failed to compute cache key" in Airflow

### Error Message
```
failed to solve: failed to compute cache key: failed to calculate checksum of ref 4cecef4a-37b6-49a4-949a-884ef834a77: /dbt/: not found
```

### Common Causes
1. **Missing Directory Structure**
   - The DBT directory is not properly mounted in the Airflow container
   - Directory permissions issues on the new computer
   - Incorrect file paths in docker-compose.yml

2. **Docker Volume Issues**
   - Volumes not properly created
   - Cached volumes from previous runs
   - Permission conflicts between host and container

3. **File System Differences**
   - Host (macOS) vs container (Linux) differences
   - Case sensitivity differences
   - Line ending differences (CRLF vs LF)

### Step-by-Step Solutions

1. **Clean Docker Environment First**
```bash
# Stop all containers
docker-compose down

# Remove all volumes
docker-compose down -v

# Clean Docker cache
docker system prune -a

# Remove any existing volumes
docker volume prune
```

2. **Check Directory Structure**
```bash
# Ensure these directories exist
mkdir -p ./dbt
mkdir -p ./airflow/dags
mkdir -p ./airflow/logs
mkdir -p ./airflow/plugins
```

3. **Fix Permissions**
```bash
# macOS:
chmod -R 755 ./dbt
chmod -R 755 ./airflow
chmod 644 docker-compose.yml
```

4. **Verify docker-compose.yml Volume Mappings**
```yaml
services:
  airflow-webserver:
    volumes:
      - ./dbt:/opt/airflow/dbt
      - ./airflow/dags:/opt/airflow/dags
      - ./airflow/logs:/opt/airflow/logs
      - ./airflow/plugins:/opt/airflow/plugins

  dbt:
    volumes:
      - ./dbt:/dbt
```

5. **Rebuild and Start Services**
```bash
# Rebuild all containers
docker-compose build --no-cache

# Start services
docker-compose up -d
```

### Prevention Steps for Future Deployments

1. **Directory Structure Check**
```
project_root/
├── airflow/
│   ├── dags/
│   ├── logs/
│   └── plugins/
├── dbt/
│   ├── models/
│   └── profiles.yml
└── docker-compose.yml
```

2. **File Permission Requirements**
- All directories should be readable and executable (755)
- Configuration files should be readable (644)
- Ensure the current user has appropriate permissions

3. **Docker Configuration Best Practices**
- Use relative paths in volume mappings
- Avoid hardcoded absolute paths
- Use consistent naming for volumes

4. **macOS Host / Linux Container Compatibility**
- Use forward slashes (/) in paths
- Keep line endings consistent (preferably LF)
- Use lowercase for file and directory names

### Quick Verification Steps

1. **Check Container Status**
```bash
docker-compose ps
```

2. **Verify Volume Mounts**
```bash
docker-compose exec airflow-webserver ls -la /opt/airflow/dbt
```

3. **Check Logs**
```bash
docker-compose logs airflow-webserver
```

### Additional Considerations

1. **System Requirements**
- Ensure Docker Desktop has sufficient resources allocated
- Minimum 4GB RAM recommended
- Adequate disk space for volumes

2. **Network Configuration**
- Check if required ports are available
- Verify no firewall blocking
- Ensure Docker network driver is working

3. **Version Compatibility**
- Docker version compatibility
- Docker Compose version
- Host OS compatibility

### When Nothing Else Works

1. **Complete Reset**
```bash
# Stop and remove everything
docker-compose down -v
docker system prune -a --volumes

# Remove project directory
rm -rf ./project_directory

# Clone/copy fresh project
git clone <project_repo> or copy fresh files

# Follow setup guide from scratch
```

2. **Verify System Requirements**
- Check Docker Desktop settings
- Verify system resources
- Update Docker if needed

3. **Contact Support**
- Check project documentation
- Review issue tracker
- Consult with team members 
---

# Linux / DataOps additions

## dbt: `Login timeout expired` / cannot connect to `host.docker.internal`
`host.docker.internal` only exists on Docker Desktop (macOS/Windows). Inside compose,
use the service name: `DBT_SQLSERVER_HOST=sqlserver` (already the default in `.env.example`).

## `Login failed for user ...`
The dbt login does not exist yet or its password differs from `.env`. Re-run (idempotent):
```bash
set -a; . ./.env; set +a
docker compose exec -T -e DBT_SQLSERVER_USER -e DBT_SQLSERVER_PASSWORD sqlserver bash -s < scripts/create_dbt_user.sh
```

## Airflow: `Permission denied` on `/opt/airflow/logs` or `dbt/target`
Containers run as `AIRFLOW_UID`. On Linux set it to `id -u` in `.env`, then fix ownership once:
```bash
docker compose run --rm --user root airflow-scheduler chown -R "$(id -u)":0 /opt/airflow/logs /opt/airflow/dbt
docker compose up -d
```

## Compose: `set SQLSERVER_SA_PASSWORD in .env` (or another `set ... in .env`)
A required variable is missing. Copy `.env.example` to `.env` and fill it in.

## dbt docs on port 8001 not reachable
`dbt docs serve` must listen on all interfaces inside the container:
`docker compose exec dbt bash -c "dbt docs generate && dbt docs serve --host 0.0.0.0 --port 8001"`.

## `dbt source freshness` reports ERROR STALE
Expected: AdventureWorks2014 is a static sample last modified in 2014. The Airflow gate only
alerts unless `FRESHNESS_ENFORCE=true`. See docs/TESTING.md.

## Two DAG runs collide / `target/` lock errors
The DAG uses `max_active_runs=1` and writes dbt artifacts to `/tmp/dbt_target`. Do not run
`dbt` manually in the Airflow containers while the DAG runs; use the `dbt` container instead.

## sqlfluff: `Found unparsable section` on `class` / `style`
They are T-SQL keywords. Quote them in SQL (`[class] as product_class`).

## `dbt_utils.expression_is_true` / `equal_rowcount` fail with SQL Server syntax errors
The T-SQL overrides in `macros/dbt_utils_sqlserver.sql` must be active: keep the `dispatch`
block in `dbt_project.yml` and run `dbt deps`.

## Deployment rolled back
Open the workflow artifact `deployment-<env>-<id>` (`deploy.log`, `<step>_run_results.json`,
`health.md`). Production already runs on the previous data; fix forward with a PR.
See docs/DEPLOYMENT_RUNBOOK.md.

## Grafana panels show "No data" / datasource error
Check `DBT_SQLSERVER_USER` / `DBT_SQLSERVER_PASSWORD` in `.env`, then
`docker compose restart grafana`. Deployment panels need at least one `deploy.sh` run
(the `audit` / `monitoring` schemas are created by the first `dbt run`).

## IDE shows YAML errors like "Missing property arguments" in schema.yml
That is the dbt *Fusion* JSON schema used by some editor extensions. dbt-core 1.8 parses these
files correctly (`dbt parse` passes); the warnings can be ignored.
