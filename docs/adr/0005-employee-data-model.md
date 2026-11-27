# 0005 — Employee data model and integrity in the database

Status: Accepted

## Context
Brief requires full name, job title, country, salary, "plus other meaningful data".
The seed script will bulk insert (bypassing model validations — see 0009), so
invariants must also live in the database.

## Decision

| Column            | Type     | Constraints                                              | Why |
|-------------------|----------|----------------------------------------------------------|-----|
| `first_name`      | string   | NOT NULL                                                 | Seed data is first + last; enables sorting/search by either |
| `last_name`       | string   | NOT NULL                                                 | `full_name` is derived, not stored |
| `email`           | string   | NOT NULL, UNIQUE; normalised to lowercase before save    | Natural identity; prevents duplicates |
| `job_title`       | string   | NOT NULL; validated against allowed list (0006)          | Required by brief |
| `department`      | string   | NOT NULL; derived from job title in v1                   | Common HR slice |
| `country_code`    | string(2)| NOT NULL; validated against supported countries (0009)   | ISO 3166-1 alpha-2; currency derived (0003) |
| `salary_minor`    | integer  | NOT NULL, CHECK (salary_minor > 0)                       | Annual, minor units, local currency (0003) |
| `employment_type` | string   | NOT NULL, CHECK in (full_time, part_time, contract)      | Affects how HR reads pay |
| `hire_date`       | date     | NOT NULL; **not in the future** (model validation)       | Records are for people who have joined; offers are out of scope |
| `status`          | string   | NOT NULL, default `active`, CHECK in (active, terminated)| Soft delete (0004) |
| `terminated_on`   | date     | NULL iff active (CHECK); ≥ hire_date                     | Soft delete (0004) |
| timestamps        |          |                                                          | |

"Not in the future" is a model validation, not a DB CHECK — it depends on the current date,
and tests freeze time for it (0011).

### Indexes
- `UNIQUE (email)`
- `(country_code, job_title)` — title-in-country average, filters
- `(country_code, salary_minor)` — min/max/median per country
- `(status)` — or make the above compound with status if EXPLAIN shows a need
- `(last_name, first_name)` — default list ordering

## Consequences
- Invariants hold even for bulk inserts and future non-Rails writers.
- Model validations duplicate DB constraints deliberately: friendly errors in the UI,
  hard guarantees in the DB.
- Name search uses `LIKE` with leading wildcard (no index use). Fine at 10k rows;
  revisit with FTS5 / trigram if the dataset grows by orders of magnitude.

## Out of scope (v1)
Manager hierarchy, compensation history, bonuses/equity, future-dated hires/offers,
PII beyond name and work email.
