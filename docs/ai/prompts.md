# AI usage log

How AI was used to build this project, and the decisions I made along the way.

## Working method

- **Spec first.** The product spec with acceptance IDs (`docs/spec/product.md`), the API contract
  (`docs/spec/api.md`) and the ADRs (`docs/adr/`) were written and agreed before any code.
  Claude Code implemented from them, one set of acceptance IDs at a time.
- **Test first.** `CLAUDE.md` sets the rules (TDD, no floats in money, no new dependencies without
  asking), and the `/tdd <IDs>` command makes the agent write failing tests and stop. I reviewed
  the tests before any implementation, then every diff.
- **Decisions are mine.** I set the scope, made every design call and reviewed every plan, test
  and change. Claude Code proposed; I accepted, changed or rejected.
- **An additional reviewer.** I used Claude chat to cross-check plans and catch drift in Claude
  Code's output before approving.

---

## Design and spec

### 01 — Plan and design options
- **Prompt:** the assessment brief and the job description, with instructions to plan the work
  spec-driven and test-first, and to discuss the app's design.
- **Decisions:**
  - Soft delete (`active` / `terminated`) instead of hard delete; GDPR erasure as a future step.
  - Salaries in each country's local currency; converting to USD left as a future UI feature.
  - Job titles as a validated list for now; a lookup table later.
  - Insights limited to headcount, min, max, average and median; compa-ratio and tenure later.
  - React served by Rails as one deployable; SQLite (with Postgres as the scaling path).

### 02 — ADRs and acceptance tests
- **Prompt:** draft the ADRs and acceptance-test skeletons from the agreed decisions.
- **Decisions:**
  - Salaries as **integer minor units** (paise, cents), not whole units or `decimal`: pay
    components and monthly figures have fractions, and `decimal` is stored as a float on SQLite.
  - **Banker's rounding** for averages and medians, to avoid upward drift.
  - Terminating an already-terminated employee is an error (422), not a silent success.

### 03 — API contract
- **Prompt:** write `docs/spec/api.md` from the ADRs and acceptance IDs.
- **Decisions:** sorting by salary requires a country filter, and changing an employee's country
  requires a salary in the same request, so amounts in different currencies are never mixed.

---

## Implementation

### 04 — Skeleton and CI
- **Prompt:** set up RSpec, Vitest and CI (RuboCop, Brakeman, RSpec, ESLint, Vitest, build), with
  one passing test on each side and no feature code.
- **Decisions:**
  - Upgraded Ruby to 3.4.13 when Brakeman flagged CVE-2026-132825, instead of silencing it.
  - MSW 2 instead of the day-old MSW 3: breaking changes, nothing we needed.

### 05 — Money value object and country registry
- **Prompt:** `/tdd MONEY-01…07`, plus a country registry (currency and decimal places) in
  `config/countries.yml`.
- **Decisions:**
  - Strict parsing: digits with optional decimals, no more decimals than the currency allows.
  - Zero is valid money; "salary must be positive" belongs to the Employee model.

### 06 — Employee model and migration
- **Prompt:** `/tdd EMP-CREATE-02…06 EMP-TERM-05 EMP-UPDATE-05`, with every ADR 0005 constraint in
  the migration.
- **Decisions:**
  - A salary maximum, enforced in the database too, so totals can never overflow.
  - Whitespace trimmed and country codes upper-cased in the model.
  - Money stays independent of the API: the model translates its errors into API wording.
  - Tests grouped by attribute, one behaviour per test; tests of index structure dropped.

### 07 — Employees API
- **Prompt:** five `/tdd` cycles: show, create, update and terminate, and list with search,
  filters, sorting and pagination.
- **Decisions:**
  - Ids must be digits: `/employees/12abc` was silently returning employee 12.
  - Two simultaneous creates with one email return 422, not a 500 (the unique index catches it).
  - Search also matches the full name ("asha rao"), since that's what an HR manager types.
  - Enabled RuboCop's `Rails/Date` check, because a frozen-time test can't catch `Date.today` on a
    UTC CI server.
  - **Scope cut:** errors raised before a controller runs (e.g. malformed query strings) keep
    Rails' default responses. Making them use the JSON envelope needed custom middleware; not
    worth it for a single-client app. Documented as a known limitation.
  - **Known limitation:** concurrent edits to one employee aren't detected; optimistic locking is
    the future fix.

### 08 — Seeder
- **Prompt:** `/tdd SEED-01…09`: 10,000 deterministic employees, bulk inserted, refusing to run in
  production unless forced.
- **Decisions:**
  - Salary = a point within the title's band, skewed low, × a country multiplier. No separate
    random "jitter", which pushed salaries outside the band. The skew puts the median below the
    average, as in real pay data.
  - Lowered India's multiplier: the proposed salaries were top-tier, not typical.
  - Result: ~0.75 s for 10,000 employees, against ~4.5 s with a `create!` loop.

### 09 — Insights
- **Prompt:** two `/tdd` cycles: the query objects, then the endpoints with timings on the
  10,000-employee seed.
- **Decisions:**
  - Averages from integer `SUM` and `COUNT`, never SQL `AVG` (a float).
  - Added a check that all figures are integers: RSpec's `eq` treats `250` and `250.0` as equal.
  - A rare race (a country emptied between two queries) could divide by zero. Rejected a clever
    transaction-based fix for a one-line guard.
  - Result: p95 ≤ 6 ms against a 100 ms budget; every insight query uses an index.

### 10 — Frontend
- **Prompt:** two `/tdd` cycles: the employee screens, then the insights page. Mantine defaults,
  amounts kept as strings end to end.
- **Decisions:**
  - Too many decimals shows an error, rather than silently dropping keystrokes (`1500.5` yen would
    have become `15005`).
  - Changing an employee's country clears the salary field.
  - Added the missing `GET /api/v1/meta` endpoint, found when the UI ran against the real server.
  - A test with an amount beyond JavaScript's number precision proves no float reaches the screen.

### 11 — Deploy
- **Prompt:** one Docker image (frontend built in a Node stage), Rails serving the app for every
  page URL, SQLite on a volume, verified locally before deploying to Railway.
- **Decisions:**
  - The built page is served with `no-cache` for `/` too. Rails was serving it as a static file
    cached for a year, so returning users would see a blank page after a redeploy.
  - Seeded production once, deliberately (`FORCE_SEED=1`), after checking the first boot doesn't seed.

---

## Where AI got it wrong

| Phase | What happened | What I did |
|-------|---------------|------------|
| 06 | Changed the Money object's error message to the API's wording, coupling a domain object to the API | Kept Money's message; the model translates it |
| 07 | Flagged, but didn't fix, ids like `12abc` resolving to a different employee | Restricted ids to digits |
| 09 | Kept a test I'd asked to drop | Asked again at the test review |
| 09 | Proposed an unverified, overly clever transaction to fix a rare race | Chose a one-line guard |
| 10 | Never built `GET /api/v1/meta`; the frontend tests mocked it, so they passed | Added it as a small backend cycle |
