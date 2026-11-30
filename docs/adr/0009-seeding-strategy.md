# 0009 — Seeding: config-driven, deterministic, bulk insert

Status: Accepted

## Context
Engineers run the seed regularly; its speed matters. 10,000 employees, full names from
`first_names.txt` × `last_names.txt`. Other attributes are unspecified.

## Decision
- Logic lives in a plain Ruby class (e.g. `EmployeeSeeder`), injectable with:
  count, random generator, reference date, data sources. `db/seeds.rb` is a one-line call. → unit-testable.
- Data files:
  - `db/seeds/data/first_names.txt`, `last_names.txt` (one per line; read once into memory)
  - `config/countries.yml` — code, currency, minor-unit exponent, headcount weight, salary multiplier
  - `config/job_titles.yml` — title, department, headcount weight, base salary band
  (countries and titles live in `config/` because the app validates against them, not just the seeder)

### v1 countries

| Code | Country              | Currency | Exponent | Headcount weight |
|------|----------------------|----------|----------|------------------|
| IN   | India                | INR      | 2        | 35% |
| US   | United States        | USD      | 2        | 20% |
| GB   | United Kingdom       | GBP      | 2        | 10% |
| DE   | Germany              | EUR      | 2        | 8%  |
| CA   | Canada               | CAD      | 2        | 7%  |
| AU   | Australia            | AUD      | 2        | 6%  |
| SG   | Singapore            | SGD      | 2        | 6%  |
| AE   | United Arab Emirates | AED      | 2        | 5%  |
| JP   | Japan                | JPY      | 0        | 3%  |

JP is included deliberately: a zero-exponent currency proves the money handling (0003)
doesn't assume two decimal places.

### Generation rules
- **Deterministic**: one seeded `Random` instance passed everywhere (`sample(random: rng)`,
  `shuffle(random: rng)`); a fixed reference date instead of `Date.today`. Same seed ⇒ same data.
- **Realistic distribution**: weighted country and title selection (pyramid org: many engineers,
  few managers), salary = title band × country multiplier × bounded jitter, expressed in the
  country's currency, stored in minor units (whole-unit amounts are fine for seed data).
- `hire_date` within the 10 years before the reference date; ~5% `terminated` with
  `hire_date ≤ terminated_on ≤ reference date`; employment type weighted toward full-time.
- **Unique emails**: name + sequence number (`first.last.<n>@example.com`) — no collision checks needed.
- **Fast**: build attribute hashes in memory, `insert_all` in batches (~1,000) inside one transaction;
  set timestamps explicitly (insert_all doesn't).
- **Idempotent**: clear employees first (`delete_all`) so re-runs give the same dataset.

## Consequences
- Validations/callbacks are bypassed → DB constraints (0005) are the safety net;
  a seeder spec asserts a sample of generated rows is also `valid?` at the model level.
- Seed time is measured and documented: naive `create!` loop vs `insert_all`
  (`create!` loop ~4.5 s vs `insert_all!` ~0.6 s on Apple M1).
- Refuses to run in production unless explicitly forced (guard against wiping real data).

## Note on name files
The brief references `first_names.txt` / `last_names.txt`; requested from the recruiter.
Until received, curated lists are committed with their provenance noted in the README.

## Amendment (2026-11-29)
Salary generation is simplified: no separate jitter. Each job title has a salary band
(min–max, in reference units), and salary = a point within the band, mildly skewed toward
the lower end, × the country's multiplier, rounded to the nearest 1,000 local units, stored
in minor units. The band alone provides the variation. A separate jitter pushed salaries
outside the configured band and needed clamping or a narrowed band to compensate.
The skew makes the median sit below the average, as in real pay data.
