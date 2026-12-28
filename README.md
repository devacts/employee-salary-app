# Salary Management Tool

A tool for the HR Manager of a ~10,000-person organisation spread across nine countries:
keep employee records accurate and see pay per country and per job title at a glance.

**Live app:** https://employee-salary-app-production.up.railway.app/
**Stack:** Ruby on Rails 8 (API) · React + TypeScript (Vite, Mantine) · SQLite · Railway

## What it does

- **Employees:** list with search (first, last or full name, or email), filters by country, job
  title and status, and pagination. Add, edit and terminate employees. "Delete" is a soft delete:
  terminated employees are kept, read-only, and hidden from the list by default.
- **Salaries in local currency:** each employee is paid in their country's currency (INR, USD,
  GBP, EUR, JPY …), shown with the right number of decimals (JPY has none).
- **Insights:** headcount per country; for a selected country, headcount, minimum, maximum,
  average and median salary; and the same figures per job title, sortable by average.
  Only active employees count.

## Documentation

| What | Where |
|------|-------|
| Product spec and acceptance criteria (with IDs used in test names) | [docs/spec/product.md](docs/spec/product.md) |
| API contract | [docs/spec/api.md](docs/spec/api.md) |
| Architecture decisions (13 ADRs, with trade-offs) | [docs/adr/](docs/adr/README.md) |
| How AI was used, and the decisions made along the way | [docs/ai/prompts.md](docs/ai/prompts.md) |
| Rules for the coding agent, and the TDD command | [CLAUDE.md](CLAUDE.md) · [.claude/commands/tdd.md](.claude/commands/tdd.md) |

## Architecture

```mermaid
flowchart LR
  B[Browser] -->|"/ and page URLs"| H[HomeController<br/>serves the built React app]
  B -->|"/assets/*"| S[Static files in public/]
  B -->|"/api/v1/*"| A[API controllers]
  A --> Q[Query objects<br/>search · insights]
  A --> M[Employee model<br/>Money · Country · JobTitle]
  Q --> D[(SQLite<br/>on a volume)]
  M --> D
```

- **One deployable** (ADR 0001): the Docker build compiles the React app and copies it into
  Rails' `public/`. Rails serves the API under `/api/v1` and the app for every page URL;
  React handles page routing in the browser.
- **Thin controllers:** list logic in an `EmployeesSearch` query object, insights in
  `app/queries/salary_insights/`, business rules (`update_active!`, `terminate!`) in the model,
  explicit serializers, and one JSON error envelope for controller errors (ADR 0010).
- **Integrity in the database** (ADR 0005): NOT NULL, CHECK and unique constraints back every
  model validation, so bulk inserts can't create bad data.
- **Reference data** (countries with currency and exponent, job titles with departments) lives in
  `config/countries.yml` and `config/job_titles.yml` and is exposed through `GET /api/v1/meta`.

## Key trade-offs

Each is explained in its ADR, with the alternatives considered.

- **Money is never a float** (ADR 0003): salaries are integer **minor units** in the country's
  currency, decimal strings at the API, banker's rounding for averages and medians. A `decimal`
  column would silently be a float on SQLite. Salaries aren't compared across currencies.
- **Soft delete** (ADR 0004): terminating keeps the record for history; terminated employees are
  read-only and excluded from insights. Permanent erasure (e.g. GDPR) is a future step.
- **SQLite** (ADR 0002): zero ops and fast tests at this size; one app instance. Postgres is the
  move for multiple instances or heavier reporting.
- **Insights computed on demand** with SQL (ADR 0007, 0008): no caching or summary tables;
  averages from integer `SUM`/`COUNT` (never SQL `AVG`), median picked by position in SQL.
- **Job titles as a validated list** (ADR 0006), not a table yet.

## Performance

Measured on the 10,000-employee seed (development mode, Apple M1):

| | Result |
|---|---|
| Insight endpoints, p95 over 200 requests | ~5 ms (headcount overview), ~6 ms (India, the largest country); budget 100 ms |
| Insight queries | every one uses an index (`EXPLAIN QUERY PLAN`) |
| Seeding 10,000 employees | ~0.75 s; writing the same rows with a `create!` loop takes ~4.5 s, `insert_all!` in batches of 1,000 in one transaction ~0.6 s |
| Backend test suite | 364 examples, ~2 s |

## Running locally

Requirements: Ruby 3.4.13 (`.ruby-version`), Node 24 (`frontend/.nvmrc`).

```bash
bundle install
bin/rails db:prepare
bin/rails db:seed                      # 10,000 employees
bin/rails s                            # API on :3000

cd frontend && npm ci && npm run dev   # app on http://localhost:5173 (proxies /api to :3000)
```

To serve the built app from Rails locally, run `bin/build-frontend`.
Run it again after frontend changes; the app is then on http://localhost:3000.

## Tests

```bash
bin/rspec                              # backend: models, query objects, request specs
bin/rubocop && bin/brakeman --no-pager
cd frontend && npm test -- --run && npm run lint && npm run build
```

Built test-first: every acceptance criterion in `product.md` has an ID (e.g. `EMP-CREATE-03`),
tests are named with it, and each cycle's `test:` commit comes before its `feat:` commit.
CI (GitHub Actions) runs all of the above on every push.

## Seed data

`bin/rails db:seed` **replaces all employees** with 10,000 generated ones (ADR 0009). It's
deterministic: the same seed always produces the same data. Countries and job titles are picked
by headcount weight, and salaries fall within each title's band, adjusted by country and skewed
toward the lower end (so the median sits below the average, as in real pay data).

In production it runs only when forced: `FORCE_SEED=1 bin/rails db:seed`.

The name lists in `db/seeds/data/` are not the files the brief refers to (requested from the
recruiter, not yet received). They were generated with an AI assistant (Claude) as common given
names and surnames from the nine seeded countries, in ASCII letters only.

## Deploy

One Docker image serves the API and the React app, hosted on Railway (ADR 0001, 0013).

1. Create a Railway service from this repository. It builds the `Dockerfile`.
2. Attach a volume to the service, mounted at `/rails/storage`. The SQLite databases live there.
3. Set the service variables:
   - `RAILS_MASTER_KEY`: the contents of `config/master.key` (never commit it).
   - `RAILWAY_RUN_UID=0`: the image runs as a non-root user, which can't write to the Railway
     volume otherwise.
4. Deploy, then generate a public domain with target port `80`. The first boot creates the
   database and does **not** seed it.
5. Seed **once**, in a shell inside the running service (`railway ssh`):
   ```bash
   FORCE_SEED=1 bin/rails db:seed
   ```
   This replaces all employees, so don't repeat it on later deploys.

There is no authentication in v1: anyone with the URL can view and change the data.

To run the production image locally:

```bash
docker build -t employee_salary_app .
RAILS_MASTER_KEY="$(cat config/master.key)" docker run -d --name salary -p 8080:80 \
  -e RAILS_MASTER_KEY -v salary_storage:/rails/storage employee_salary_app
docker exec -e FORCE_SEED=1 salary bin/rails db:seed
```

The app is then at http://localhost:8080.

## Known limitations

- **Concurrent edits aren't detected:** a PATCH racing a DELETE could modify a terminated
  employee, and two people editing one record means the last save wins.
- **Errors raised before a controller runs** (malformed query strings, unknown API versions) and
  unexpected 500s use Rails' default responses: correct status, no details in production, but not
  the JSON envelope (ADR 0010 amendment).
- **Search ignores case only for A–Z** (SQLite `LIKE`): "émile" doesn't find "Émile", and accents
  never match. Seed names are ASCII-only, so the demo data isn't affected.
- No authentication or roles.

## Next steps / good to have

- Authentication and roles: an HR Manager login, so the data isn't open to anyone with the URL
- Compa-ratio (salary vs. the average for the same title and country) with outlier flags
- Average salary by tenure band
- Job title and department tables, then pay bands per title and country (ADR 0006)
- Reactivating a terminated employee (rehire)

## Future improvements

- Optimistic locking (`lock_version`, 409 Conflict) for concurrent edits
- A production-only `exceptions_app` so every API error uses the envelope
- Unicode case-insensitive search (a lowercased search column, or Postgres `ILIKE`)
- FX-normalised view for comparing salaries across countries
- GDPR erasure (hard delete or anonymisation) with an audit trail
- Postgres when multiple instances or heavier reporting are needed

## How AI was used

Built with **Claude Code** as the coding agent, spec-first and test-first:

- The spec, API contract and ADRs were written and agreed **before any code**; the agent
  implemented from acceptance IDs.
- [CLAUDE.md](CLAUDE.md) sets the rules (TDD, no floats in money, no new dependencies without
  asking), and the `/tdd <IDs>` command stops after the failing tests so I review them before
  any implementation.
- I made the design and scope decisions and reviewed every plan, test and change. Claude chat
  served as an additional reviewer, to cross-check plans and catch drift in the agent's output.

The decisions, scope cuts and the agent's mistakes are logged in
[docs/ai/prompts.md](docs/ai/prompts.md).

AI made writing code fast, and reviewing became the bottleneck, so I focused review where the
risk was: money, the API contract, database constraints and terminated employees.
