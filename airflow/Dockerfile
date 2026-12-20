FROM apache/airflow:2.7.1-python3.9

USER root

# Microsoft ODBC Driver 18 for SQL Server (amd64 and arm64 / Apple Silicon)
RUN rm -f /etc/apt/sources.list.d/pgdg.list \
    && mkdir -p /etc/apt/keyrings \
    && curl -fsSL https://packages.microsoft.com/keys/microsoft.asc \
       | gpg --dearmor -o /etc/apt/keyrings/microsoft.gpg \
    && echo "deb [arch=$(dpkg --print-architecture) signed-by=/etc/apt/keyrings/microsoft.gpg] https://packages.microsoft.com/debian/11/prod bullseye main" \
       > /etc/apt/sources.list.d/mssql-release.list \
    && apt-get update \
    && ACCEPT_EULA=Y apt-get install -y --no-install-recommends msodbcsql18 unixodbc \
    && apt-get clean \
    && rm -rf /var/lib/apt/lists/*

USER airflow

# Pinned Python dependencies (apache-airflow is pinned too, so pip never
# upgrades Airflow while resolving dbt's requirements).
COPY requirements.txt /opt/airflow/requirements.txt
RUN pip install --no-cache-dir -r /opt/airflow/requirements.txt

# DAGs, plugins and the dbt project are mounted at runtime by docker-compose.
COPY --chown=airflow:root dags/ /opt/airflow/dags/
COPY --chown=airflow:root plugins/ /opt/airflow/plugins/
