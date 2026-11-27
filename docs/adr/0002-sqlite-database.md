# 0002 — SQLite as the relational database

Status: Accepted

## Context
10,000 employees, a single HR Manager persona, low write concurrency.
The brief suggests SQLite. Rails 8 treats SQLite as a first-class production
database (WAL mode by default, sensible pragmas).

## Decision
Use SQLite in all environments, with the database file on a persistent volume in production.

## Consequences
- Zero ops: no separate DB service, trivial local setup, fast test suite.
- Single application instance only (the DB file lives on one volume). Fine for this load.
- No `percentile_cont`; median needs a portable approach (see 0008).
- Keep SQL portable (ActiveRecord / Arel, no SQLite-only functions outside query objects)
  so moving to Postgres/MySQL is a config + small query-object change.

## When to revisit
Multiple app instances, many concurrent writers, need for read replicas,
or reporting workloads beyond a single node → Postgres (preferred) or MySQL.
Postgres is preferred because it has better managed-hosting options (e.g. Neon, Railway, Aiven)
and native `percentile_cont` for medians. Moving means changing `database.yml`, adding a
Postgres service in CI, and swapping the median strategy in the query object (0008).
