# 0003 — Salary as integer minor units in the country's local currency

Status: Accepted

## Context
Employees are spread across countries. Required insights are *per country*
(min / max / average, average per job title within a country). Averaging
salaries across different currencies is meaningless without FX conversion.
Pay will later be broken into components and monthly figures, which have fractional parts.
Floating point is unsafe for money — and on SQLite a `decimal` column is not exact:
values with a fractional part get NUMERIC affinity and are stored as 8-byte floats,
so `SUM`/`AVG` would run in floating point.

## Decision
- `salary_minor` is the **annual gross salary** stored as an **integer in minor units**
  of the country's currency (paise, cents, …). E.g. ₹24,00,000.50 → `240000050`.
- Currency is **derived from the country** via a single country registry
  (ISO 3166-1 alpha-2 → ISO 4217 code + **minor-unit exponent**). Not stored per employee.
- The exponent comes from ISO 4217 (2 for INR/USD/EUR…, 0 for JPY). Code never hard-codes `/ 100`.
- **API boundary**: amounts travel as **decimal strings**, never JSON floats.
  - Input: `"salary": "2400000.50"` — at most `exponent` fractional digits, else 422.
  - Output: `"salary": { "amount": "2400000.50", "currency": "INR" }`.
  - Conversion lives in one small `Money`-like value object (no gem).
- All insights are computed per country, in minor units, displayed in that country's currency.

### Rounding (averages, medians, any derived amount)
- **Banker's rounding (round half to even) to the nearest minor unit** — avoids systematic
  upward drift when many rounded values are aggregated.
- Exact arithmetic: get integer `SUM` and `COUNT` from SQL, divide in Ruby with
  `Rational`/`BigDecimal`, then round with `half: :even`. Do **not** use SQL `AVG` (returns a float).
- Same rule for the even-count median (mean of the two middle values) — see 0008.

## Consequences
- Exact storage and exact aggregation on every database (SQLite, Postgres, MySQL).
- Fractional pay is supported now; components / monthly pay can build on the same representation.
- No cross-country salary comparison in v1 — the UI must not imply one.
- Cannot represent an employee in India paid in USD (e.g. contractors). Acceptable for v1.
- Every amount needs the currency exponent to format/parse — enforced by the value object and tests
  (JP is seeded specifically to exercise exponent 0).

## Alternatives considered
- `decimal(15,2)` — exact on Postgres, **float in disguise on SQLite**; rejected.
- Whole major units — simpler, but blocks fractional components later; rejected.
- `money-rails` gem — fine, but a small value object covers our needs without a dependency.
- Store everything in USD — HR thinks in local pay; conversion rates drift.

## Next steps
- UI-level FX normalisation (display-only conversion with a dated rate).
- Compensation components table (basic, allowances, …) using minor units.
- Derived monthly pay (annual ÷ 12, banker's rounding) — computed, never stored.
