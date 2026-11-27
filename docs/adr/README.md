# Architecture Decision Records

Lightweight ADRs (Context → Decision → Consequences). Status is one of
`Proposed`, `Accepted`, `Superseded by NNNN`. Each ADR is short on purpose:
it records *why*, the code records *how*.

| #    | Title                                                        | Status   |
|------|--------------------------------------------------------------|----------|
| 0001 | [Single deployable: Rails API serving the built React app](0001-single-deployable-rails-serves-react.md) | Accepted |
| 0002 | [SQLite as the relational database](0002-sqlite-database.md) | Accepted |
| 0003 | [Salary as integer minor units in the country's local currency](0003-salary-local-currency-integer.md) | Accepted |
| 0004 | [Soft delete via employment status](0004-soft-delete-via-status.md) | Accepted |
| 0005 | [Employee data model and integrity in the database](0005-employee-data-model.md) | Accepted |
| 0006 | [Job title as a validated string; lookup table deferred](0006-job-title-validated-string.md) | Accepted |
| 0007 | [Insights computed on demand with SQL aggregates](0007-insights-on-demand-sql.md) | Accepted |
| 0008 | [Median calculation that works on SQLite](0008-median-on-sqlite.md) | Accepted |
| 0009 | [Seeding: config-driven, deterministic, bulk insert](0009-seeding-strategy.md) | Accepted |
| 0010 | [REST API shape: versioning, pagination, errors](0010-api-shape.md) | Accepted |
| 0011 | [Testing strategy and TDD workflow](0011-testing-strategy-tdd.md) | Accepted |
| 0012 | [AI-assisted, spec-driven development workflow](0012-ai-assisted-workflow.md) | Accepted |
| 0013 | [Hosting on Railway with a persistent volume](0013-hosting-railway.md) | Accepted |

## Deferred (captured as "next steps", not decided yet)

- Job title / department lookup tables (see 0006)
- Compa-ratio and average salary by tenure band insights (see 0007)
- FX normalisation for cross-country comparison in the UI (see 0003)
- Permanent (hard) delete / anonymisation for GDPR erasure requests (see 0004)
- Postgres/MySQL when concurrency or multi-instance deployment is needed (see 0002)
- Authentication & role-based access (HR Manager only) — out of scope for the exercise, called out explicitly
