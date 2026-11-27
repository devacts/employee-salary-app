# 0008 — Median calculation that works on SQLite

Status: Accepted

## Context
Averages are skewed by a few high earners; HR benefits from the median.
SQLite has no `percentile_cont`.

## Decision
- Compute median in SQL, portable approach: order `salary_minor` within the group and pick the
  middle row (odd count) or the two middle rows (even count), using either
  `LIMIT/OFFSET` or a `ROW_NUMBER()` window function.
- Even count: mean of the two middle values computed exactly in Ruby, then
  **banker's rounding to the minor unit** (0003).
- Encapsulated inside the insights query object, so the strategy can be swapped.

## Consequences
- Works on SQLite, Postgres and MySQL 8.
- Tests must cover: odd count, even count (with and without a .5 tie), single employee, no employees.

## Alternatives considered
- Load salaries into Ruby and compute — simple, fine at 10k, but moves data out of the DB;
  acceptable fallback, not the default.
- Postgres `percentile_cont(0.5)` — the right tool once on Postgres (0002); note it returns
  a float, so the rounding rule still has to be applied deliberately.
