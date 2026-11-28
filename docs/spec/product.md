# Product Spec — Salary Management Tool

Status: Accepted · Owner: Devanshu · Related: `docs/adr/`, `docs/spec/api.md` (to write)

## 1. Problem & persona

**Persona — HR Manager** of a ~10,000-person organisation spread across several countries.
Needs to keep employee compensation records correct and answer pay questions quickly:
"What's the pay range for engineers in India?", "Is our average in Germany drifting?".

**Goals**
- G1: Maintain accurate employee records (add, view, update, terminate).
- G2: Understand pay per country and per job title within a country, at a glance.

**Non-goals (v1)**: authentication/roles, cross-currency comparison, payroll, compensation history,
bulk import/export, audit log, future-dated hires. (Listed as next steps in the README.)

## 2. Glossary
- **Active employee** — `status = active`. Only active employees count in insights.
- **Terminated** — soft-deleted, read-only (ADR 0004). Record retained.
- **Salary** — annual gross, in the employee's country currency, stored as integer
  **minor units** (paise, cents; JPY has none) (ADR 0003).
- **Banker's rounding** — round half to even, to the nearest minor unit (ADR 0003).
- **Supported countries / job titles** — fixed lists in ADR 0009 / ADR 0006.

## 3. How to read this spec
Each criterion has an ID. Tests reference the ID in their description, e.g.
`it "EMP-CREATE-03: rejects a non-positive salary"`. Suggested test layer in brackets:
`[model]`, `[money]`, `[query]`, `[request]`, `[seeder]`, `[ui]`.
Amounts in **INS-*** examples are **minor units** (e.g. `100` = ₹1.00) unless written as strings.

---

## 4. Feature: Money handling

- **MONEY-01** [money] Parsing `"2400000.50"` for INR (exponent 2) gives `240000050` minor units.
- **MONEY-02** [money] Parsing `"2400000"` for INR gives `240000000` (missing fraction is fine).
- **MONEY-03** [money] Parsing `"2400000.505"` for INR is rejected (more digits than the exponent).
- **MONEY-04** [money] For JPY (exponent 0), `"1500000"` → `1500000`; `"1500000.5"` is rejected.
- **MONEY-05** [money] Formatting `240000050` INR → `"2400000.50"`; `1500000` JPY → `"1500000"`.
- **MONEY-06** [money] Non-numeric, negative, empty and JSON-number inputs are rejected.
- **MONEY-07** [money] Banker's rounding to the minor unit: 100.5 → 100, 101.5 → 102, 100.4 → 100, 100.6 → 101.

---

## 5. Feature: Employee management

### US-1 List & find employees
> As an HR Manager, I want to browse and search employees so I can find a record quickly.

- **EMP-LIST-01** [request][ui] Given 30 active employees, when I open the employee list,
  then I see the first page of 25, sorted by last name then first name, and pagination shows 2 pages.
- **EMP-LIST-02** [request] Given employees "Asha Rao" and "Ben Rao", when I search "asha",
  then only Asha is returned (case-insensitive, matches first name, last name, full name
  "first last" or email).
- **EMP-LIST-03** [request][ui] Given employees in IN and US, when I filter by country IN,
  then only IN employees are listed.
- **EMP-LIST-04** [request] Given a filter by country and job title together, then both apply (AND).
- **EMP-LIST-05** [request][ui] Given an active and a terminated employee, when I open the list
  with no status filter, then only the active one is shown; when I filter status = terminated,
  then only the terminated one is shown.
- **EMP-LIST-06** [request] Given `per_page=500`, then at most 100 are returned.
- **EMP-LIST-07** [ui] Given no employees match, then I see an empty state with a way to clear filters.
- **EMP-LIST-08** [ui] Each row shows full name, job title, country, salary formatted with its currency, status.
- **EMP-LIST-09** [request][ui] Sorting by salary is only allowed when a country filter is set
  (salaries in different currencies aren't comparable); otherwise 400 `invalid_param`, and the UI
  disables the salary sort until a country is chosen.

### US-2 View an employee
- **EMP-VIEW-01** [request][ui] Given an employee exists, when I open their record,
  then I see all fields; salary is returned as `{ amount: "<decimal string>", currency }`.
- **EMP-VIEW-02** [request] Given an unknown id, then 404 `not_found` with the standard error envelope.

### US-3 Add an employee
> As an HR Manager, I want to add a new hire so their pay is tracked.

- **EMP-CREATE-01** [request][ui] Given valid details, when I submit the form,
  then the employee is created as `active` and I'm taken to their record with a success message.
- **EMP-CREATE-02** [model][request] Required: first name, last name, email, job title,
  country, salary, employment type, hire date — each missing field returns a field error.
  Department is set from the job title.
- **EMP-CREATE-03** [model][request] Salary must be positive and valid for the country's currency
  (MONEY-01…06); `"0"`, `"-5"`, `"abc"`, too many decimals → 422 `validation_failed` on `salary`.
- **EMP-CREATE-04** [model][request] Email must be valid format and unique (case-insensitive);
  `ASHA@x.com` conflicts with `asha@x.com`, and is stored lowercased.
- **EMP-CREATE-05** [model] Country must be a supported ISO code; job title must be in the allowed list.
- **EMP-CREATE-06** [model] Hire date cannot be in the future (tomorrow rejected, today accepted;
  time frozen in the test).
- **EMP-CREATE-07** [ui] Server validation errors are shown next to the relevant fields; input is not lost.
- **EMP-CREATE-08** [ui] Salary input shows the currency of the selected country and allows
  decimals only up to its exponent.

### US-4 Update an employee
- **EMP-UPDATE-01** [request][ui] Given an active employee, when I change job title and salary,
  then the changes persist and are reflected in the list and insights.
- **EMP-UPDATE-02** [request] Same validation rules as create (422 with envelope on failure).
- **EMP-UPDATE-03** [request][ui] Given a terminated employee, when I try to update,
  then 422 `employee_terminated` and nothing changes; the UI shows terminated records read-only.
- **EMP-UPDATE-04** [request] Status and `terminated_on` cannot be changed via update
  (only via terminate).
- **EMP-UPDATE-05** [model][request] Changing country without sending a salary → 422 on `salary`
  (the stored amount must not be silently reinterpreted in another currency).

### US-5 Terminate (soft delete) an employee
> As an HR Manager, I want to remove someone who has left without losing their history.

- **EMP-TERM-01** [ui] When I click "Terminate", then I must confirm in a dialog naming the employee.
- **EMP-TERM-02** [request] When confirmed, then status becomes `terminated`, `terminated_on` = today
  (time frozen), and the record still exists.
- **EMP-TERM-03** [request] Terminating an already-terminated employee → 422 `already_terminated`,
  `terminated_on` unchanged. The UI does not offer "Terminate" for terminated employees.
- **EMP-TERM-04** [query][request] After termination, the employee no longer counts in any insight.
- **EMP-TERM-05** [model] `terminated_on` cannot be before `hire_date`.

---

## 6. Feature: Salary insights

All insights: active employees only; amounts in the country's currency, computed in minor units;
averages and even-count medians use exact arithmetic + banker's rounding (ADR 0003, 0008).

### US-6 Country pay summary
> As an HR Manager, I want min, max, average and median salary and headcount for a country.

- **INS-CTRY-01** [query] Given active IN salaries 100, 200, 600 → headcount 3, min 100,
  max 600, average 300, median 200.
- **INS-CTRY-02** [query] Even count: 100, 200, 300, 400 → median 250.
- **INS-CTRY-03** [query] Single employee → min = max = avg = median = that salary.
- **INS-CTRY-04** [query][request] Supported country with no active employees → headcount 0 and
  null metrics (not an error); UI shows an empty state.
- **INS-CTRY-05** [query] Terminated employees and employees of other countries are excluded.
- **INS-CTRY-06** [request] Unsupported country code (e.g. `ZZ`) → 404 `country_not_supported`.
- **INS-CTRY-07** [ui] I can pick a country from a selector and see the four figures plus headcount,
  labelled with the currency.
- **INS-CTRY-08** [query] Average tie, rounds to even: 100, 101 → average 100 (100.5);
  101, 102 → average 102 (101.5).
- **INS-CTRY-09** [query] Median tie, rounds to even: 100, 101, 200, 300 → middles 101, 200 →
  150.5 → 150; 100, 103, 200, 300 → middles 103, 200 → 151.5 → 152.
- **INS-CTRY-10** [query] Non-tie fractional average: 100, 100, 101 → 100.33… → 100.

### US-7 Job title within a country
> As an HR Manager, I want the average salary for a job title in a country.

- **INS-TITLE-01** [query] Given IN Software Engineers at 100 and 300 and an IN Product Designer at 900,
  then IN / Software Engineer average = 200 (headcount 2).
- **INS-TITLE-02** [query] Same title in another country does not affect the result.
- **INS-TITLE-03** [query][request] A title with no active employees in that country is omitted
  from the breakdown; the UI shows it with "—" (titles come from `/meta`).
- **INS-TITLE-04** [ui] For a selected country I see a table of job titles with headcount and
  average (sortable by average), so I can compare roles within the country.

### US-8 Headcount overview
- **INS-HC-01** [query] Headcount per country for active employees, sorted descending.
- **INS-HC-02** [ui] Shown as a simple chart or table on the insights page; no salary
  aggregation across countries (different currencies — ADR 0003).

---

## 7. Feature: Seed data (engineer-facing)

- **SEED-01** [seeder] Running the seeder with default settings creates exactly 10,000 employees.
- **SEED-02** [seeder] Full names are combinations of entries from `first_names.txt` and `last_names.txt`.
- **SEED-03** [seeder] Same random seed and reference date ⇒ identical dataset (compare a fingerprint
  of `email, country_code, job_title, salary_minor, hire_date, status` ordered by email; ids and
  timestamps excluded). A different seed ⇒ a different fingerprint.
- **SEED-04** [seeder] Running twice leaves 10,000 employees (idempotent, not 20,000).
- **SEED-05** [seeder] All emails unique; all rows satisfy DB constraints; a sample is `valid?` at model level.
- **SEED-06** [seeder] Every supported country and job title is represented; ~5% terminated
  with `hire_date ≤ terminated_on ≤ reference date`; no hire date after the reference date.
- **SEED-07** [seeder] Salaries fall inside the configured band for their title × country.
- **SEED-08** [manual/benchmark] Seeding 10,000 rows completes in under ___ s locally
  (record measured number; compare with naive `create!` loop).
- **SEED-09** [seeder] Refuses to run against production unless explicitly forced.

---

## 8. Non-functional

- **NFR-01** List and insight endpoints respond in < 100 ms p95 with the 10k dataset locally (measure).
- **NFR-02** Backend suite < 10 s; frontend suite < 10 s; no flaky tests (time frozen where dates matter,
  no unseeded randomness, no network).
- **NFR-03** CI runs lint + tests on every push; main is always green.
- **NFR-04** App is deployed at a public URL with the 10k seed loaded.
- **NFR-05** Accessible forms: labels on all inputs, keyboard-usable dialogs.

## 9. Resolved decisions

| # | Question | Decision | Reason | ADR |
|---|----------|----------|--------|-----|
| 1 | Future hire dates? | Rejected | Records are for people who have joined; offers out of scope | 0005 |
| 2 | Edit a terminated employee? | Blocked, 422 `employee_terminated` | Don't rewrite a leaver's history; reactivation is separate | 0004 |
| 3 | Terminate twice? | 422 `already_terminated` | Surface double-submits / stale UIs instead of hiding them | 0004 |
| 4 | Unsupported country in insights? | 404 `country_not_supported` | The country resource doesn't exist | 0010 |
| 5 | Rounding rule? | Banker's rounding to the minor unit | Prevents systematic upward drift across aggregates | 0003 |
| 6 | Countries and job titles? | 9 countries (incl. JP for exponent 0), 12 titles / 6 departments | Realistic spread; exercises money edge case | 0006, 0009 |
| 7 | Salary representation? | Integer minor units, decimal strings at the API | Exact on SQLite (decimal would be float); supports fractions | 0003 |

## 10. Next steps (post-v1)
Job title/department lookup tables · compa-ratio & outlier flags · average salary by tenure band ·
FX-normalised view · compensation components & derived monthly pay · GDPR erasure (hard delete/anonymise) ·
reactivation/rehire · auth & roles · audit log · CSV export.
