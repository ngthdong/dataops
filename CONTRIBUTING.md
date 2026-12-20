# Contributing

## Branching strategy

```
main      ← production. Only merged from develop, release/* or hotfix/* (enforced by PR validation)
develop   ← integration. Every merge deploys to the development environment
feature/<short-name>, fix/<short-name>, docs/…, chore/…, ci/…, refactor/…, test/…   ← work branches
hotfix/<short-name>  ← urgent production fixes, branched from main, merged to main AND develop
```

1. `git switch develop && git pull && git switch -c feature/territory-sales`
2. Commit small, focused changes (see below).
3. Push and open a PR to `develop`. Fill in the template. CI and PR validation must be green, and at least one review is required.
4. Release: open a PR from `develop` to `main`. Merging deploys to production.

## Commit messages: Conventional Commits

```
<type>(<scope>): <summary in imperative mood>

feat(gold): add monthly territory sales mart
fix(silver): exclude zero-quantity order lines
test(gold): reconcile revenue between silver and gold
ci(deploy): add automatic rollback on failed health check
docs(runbook): document data rollback procedure
```

- **Types:** `feat`, `fix`, `docs`, `style`, `refactor`, `perf`, `test`, `build`, `ci`, `chore`, `revert`.
- **Scopes:** `bronze`, `silver`, `gold`, `monitoring`, `airflow`, `ci`, `deploy`, `docs`, …
- PR titles must use the same format. `pr-validation.yml` checks it.

## Before pushing

```bash
pre-commit run --all-files                 # sqlfluff, black, flake8, yamllint, whitespace, large files
docker compose exec dbt dbt build --select state:modified+ || docker compose exec dbt dbt build
```

## Adding a model: checklist

- [ ] Put the SQL in the right layer folder, with the `brnz_` / `slvr_` / `gld_` / `mon_` prefix.
- [ ] Gold reads only from silver; silver reads only from bronze; bronze reads only from `source()`.
- [ ] Add a model description and a description for every column in that layer's `schema.yml`.
- [ ] Test the primary key (`unique` + `not_null`) and add `relationships` for foreign keys.
- [ ] Add at least one business rule test (custom generic or singular) for derived metrics.
- [ ] If a dashboard uses the model, add it to `models/exposures.yml`.
- [ ] Regenerate the docs: `python scripts/lineage_diagram.py` (run `dbt parse` first).

## Code style

- **SQL:** lowercase keywords and identifiers, CTEs over subqueries, one column per line in final selects. Enforced by sqlfluff (`.sqlfluff`).
- **Python:** black (line length 110) and flake8.
- **YAML:** yamllint (`.yamllint.yml`).
- **Never commit credentials.** Use `.env` (git-ignored) or GitHub secrets. Read config with `env_var()` in dbt and `os.environ` in Python.
