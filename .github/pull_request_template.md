## What does this PR change?

<!-- One or two sentences. Link the issue/ticket if there is one. -->

## Type of change

- [ ] feat - new model / feature
- [ ] fix - bug fix
- [ ] refactor / perf
- [ ] docs / tests / ci

## Layers affected

- [ ] bronze  - [ ] silver  - [ ] gold  - [ ] monitoring  - [ ] Airflow  - [ ] CI/CD

## Checklist

- [ ] PR title follows Conventional Commits (`feat(gold): ...`)
- [ ] `dbt build` passes locally (`docker compose exec dbt dbt build`)
- [ ] New/changed models have descriptions and tests in `schema.yml`
- [ ] `pre-commit run --all-files` is clean (sqlfluff, black, flake8, yamllint)
- [ ] No credentials or `.env` values committed
- [ ] Docs updated (README / docs/) if behaviour changed

## How was it tested?

<!-- Commands run, row counts, screenshots of the DAG run, etc. -->
