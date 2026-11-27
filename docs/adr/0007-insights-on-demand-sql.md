# 0007 — Insights computed on demand with SQL aggregates

Status: Accepted

## Context
10,000 rows is small. GROUP BY with suitable indexes returns in milliseconds on SQLite.
Pre-aggregation (materialised tables, caches, background jobs) adds staleness and
invalidation bugs for no measurable gain at this size.

## Decision
- Each metric is a **query object** under `app/queries/salary_insights/`
  (e.g. `CountrySummary`, `JobTitleInCountry`), returning plain value objects / hashes.
- Controllers stay thin: params → query object → serializer.
- Active employees only (0004).
- Amounts in minor units; averages from integer `SUM`/`COUNT` with exact division and
  banker's rounding (0003) — never SQL `AVG`, which returns a float.
- v1 metrics:
  - Per country: headcount, min, max, average, median salary
  - Per job title within a country: headcount, average (plus min/max for context — cheap)
  - Org-wide: headcount per country (no salary aggregation across currencies — 0003)

## Consequences
- Always fresh; no cache invalidation.
- Query objects are unit-testable against small, hand-computed fixtures.
- Measure, don't guess: record EXPLAIN QUERY PLAN + timings with the 10k seed in the README.

## When to revisit
Response times above budget (target: p95 < 100 ms for insight endpoints — TBD after measuring),
or data growing to millions of rows → add caching or summary tables then.

## Next steps
- Compa-ratio (salary ÷ average for same title & country) with flagging of outliers.
- Average salary by tenure band.
