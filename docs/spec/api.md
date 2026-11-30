# API Spec — Salary Management Tool (v1)

Status: Accepted · Related: ADR 0003 (money), 0004 (soft delete), 0010 (API shape), `product.md`

Acceptance IDs in brackets (e.g. `[EMP-LIST-02]`) point to `product.md`; request specs should cover each.

## 1. Conventions

- **Base path**: `/api/v1`. JSON only (`Content-Type: application/json`). `HomeController` serves
  the built page (stored as `public/app.html`) for `/` and all page URLs, with `no-cache`. It's
  renamed from `index.html` because Rails' static file server would otherwise serve it for `/` with
  the one-year cache meant for hashed assets, and after a redeploy returning browsers would load
  stale asset names. Hashed assets keep the long cache. See ADR 0001.
- **Success envelope**: `{ "data": ..., "meta": { ... } }` (`meta` only where useful, e.g. pagination).
- **Error envelope** (every error returned by an API endpoint; see §6 for errors raised before a
  controller runs):
  ```json
  { "error": { "code": "validation_failed", "message": "Human-readable summary", "details": { "salary": ["must be greater than 0"] } } }
  ```
  `details` is present only for field-level errors.
- **Request bodies** are wrapped in a root key (`{ "employee": { ... } }`), Rails convention.
  Unknown and read-only attributes are ignored (strong parameters).
- **Dates**: ISO 8601 `YYYY-MM-DD`. **Timestamps**: ISO 8601 UTC (`2026-11-27T08:30:00Z`).
- **Money** (ADR 0003):
  - Response: `{ "amount": "2400000.50", "currency": "INR" }` — `amount` is a decimal **string**
    with exactly `exponent` fractional digits (JPY: `"1500000"`).
  - Request: a decimal **string**, at most `exponent` fractional digits, interpreted in the currency
    of the employee's country. JSON numbers are rejected (precision is not guaranteed in JSON clients).
- **Rounding**: averages and even-count medians use banker's rounding to the minor unit.
- **No authentication** in v1 (out of scope — called out in README).

### Status codes

| Code | When |
|------|------|
| 200 | Successful read, update, or terminate |
| 201 | Employee created (`Location` header set) |
| 400 | Malformed or invalid query parameters (`invalid_param`) or malformed JSON (`bad_request`) |
| 404 | Unknown employee (`not_found`), unsupported country in insights (`country_not_supported`) |
| 422 | Validation or business-rule failure (`validation_failed`, `employee_terminated`, `already_terminated`) |

### Error codes

| Code | HTTP | Meaning |
|------|------|---------|
| `bad_request` | 400 | Body is not valid JSON / root key missing |
| `invalid_param` | 400 | Query parameter has an invalid value (`details` names the param) |
| `not_found` | 404 | Resource does not exist |
| `country_not_supported` | 404 | Country code not in the supported list |
| `validation_failed` | 422 | One or more fields invalid (`details` per field) |
| `employee_terminated` | 422 | Attempt to update a terminated employee |
| `already_terminated` | 422 | Attempt to terminate an already-terminated employee |

---

## 2. Resources

### 2.1 Employee representation

```json
{
  "id": 42,
  "first_name": "Asha",
  "last_name": "Rao",
  "full_name": "Asha Rao",
  "email": "asha.rao.42@example.com",
  "job_title": "Senior Software Engineer",
  "department": "Engineering",
  "country_code": "IN",
  "salary": { "amount": "2400000.50", "currency": "INR" },
  "employment_type": "full_time",
  "hire_date": "2021-04-12",
  "status": "active",
  "terminated_on": null,
  "created_at": "2026-11-27T08:30:00Z",
  "updated_at": "2026-11-27T08:30:00Z"
}
```

| Field | Writable | Notes |
|-------|----------|-------|
| `first_name`, `last_name` | yes | required, non-blank |
| `full_name` | no | derived |
| `email` | yes | required, valid, unique (case-insensitive), stored lowercase |
| `job_title` | yes | required, one of `/meta` job titles |
| `department` | no | derived from job title |
| `country_code` | yes | required, one of `/meta` countries |
| `salary` | yes | required on create; decimal string in request, money object in response |
| `employment_type` | yes | `full_time` \| `part_time` \| `contract` |
| `hire_date` | yes | required, not in the future |
| `status`, `terminated_on` | no | changed only via `DELETE` (terminate) |
| `id`, timestamps | no | |

---

## 3. Endpoints — Employees

### 3.1 `GET /api/v1/employees` — list `[EMP-LIST-01…09]`

Query parameters (all optional):

| Param | Type | Default | Notes |
|-------|------|---------|-------|
| `q` | string | — | Case-insensitive substring match on first name, last name, full name (`first last`) or email. Surrounding spaces are stripped |
| `country_code` | string | — | Case-insensitive (`in` → `IN`). Must be supported, else 400 `invalid_param` |
| `job_title` | string | — | Must be a known title, else 400 `invalid_param` |
| `status` | `active` \| `terminated` \| `all` | `active` | |
| `page` | integer ≥ 1 | 1 | Beyond last page → empty `data`, valid `meta` |
| `per_page` | integer 1–100 | 25 | Values > 100 are clamped to 100; other invalid values → 400 `invalid_param` |
| `sort` | string | `last_name,first_name` | Comma-separated; prefix `-` for descending. Allowed: `last_name`, `first_name`, `hire_date`, `job_title`, `country_code`, `salary` |

Filters combine with AND. **`sort=salary` requires `country_code`** — salaries in different
currencies are not comparable (ADR 0003); without it → 400 `invalid_param`.
A tiebreaker on `id` is always appended so pages are stable. Sorting by name ignores case.
A repeated sort field is allowed; an empty or malformed one → 400 `invalid_param`.

- A blank parameter (`?country_code=`) is treated as absent.
- A parameter that isn't a single string (`?q[]=a`) → 400 `invalid_param`.
- `details` names every invalid parameter, not only the first.
- `total_pages` is `0` when nothing matches.

**200**
```json
{
  "data": [ { "id": 42, "full_name": "Asha Rao", "...": "employee representation" } ],
  "meta": { "page": 1, "per_page": 25, "total_count": 30, "total_pages": 2 }
}
```

**400** `invalid_param` — invalid `q`, `country_code`, `job_title`, `status`, `page`, `per_page` or `sort`,
or `sort=salary` without `country_code`.

### 3.2 `GET /api/v1/employees/:id` — show `[EMP-VIEW-01, 02]`

Returns terminated employees too.

- **200** `{ "data": <employee> }`
- **404** `not_found`

### 3.3 `POST /api/v1/employees` — create `[EMP-CREATE-01…06]`

```json
{
  "employee": {
    "first_name": "Asha",
    "last_name": "Rao",
    "email": "Asha.Rao@Example.com",
    "job_title": "Senior Software Engineer",
    "country_code": "IN",
    "salary": "2400000.50",
    "employment_type": "full_time",
    "hire_date": "2021-04-12"
  }
}
```

- New employees are always `active`; `status`/`terminated_on`/`department` in the body are ignored.
- `salary` is parsed using the exponent of `country_code`'s currency; if `country_code` is missing or
  invalid, only the country error is reported for salary-format purposes.
- **201** `{ "data": <employee> }`, `Location: /api/v1/employees/42`
- **400** `bad_request` — malformed JSON or missing `employee` root key; an empty `employee`
  object, or one with no writable attributes → 400
- **422** `validation_failed`
  ```json
  {
    "error": {
      "code": "validation_failed",
      "message": "Employee could not be saved",
      "details": {
        "email": ["has already been taken"],
        "salary": ["must have at most 2 decimal places"],
        "hire_date": ["can't be in the future"]
      }
    }
  }
  ```

### 3.4 `PATCH /api/v1/employees/:id` — update `[EMP-UPDATE-01…05]`

Partial update: only the attributes sent are changed. Same body shape and validations as create.

- **Changing `country_code` requires `salary` in the same request** — otherwise the stored amount
  would silently be reinterpreted in a different currency. Missing → 422 `validation_failed`
  on `salary` ("must be provided when country changes").
- `status`, `terminated_on`, `department` are ignored.
- `PUT` is accepted as an alias for `PATCH`.
- **400** `bad_request` — as for create: an empty `employee` object, or one with no writable
  attributes → 400
- **200** `{ "data": <employee> }`
- **404** `not_found`
- **422** `validation_failed`
- **422** `employee_terminated` — employee is terminated; nothing changes

### 3.5 `DELETE /api/v1/employees/:id` — terminate (soft delete) `[EMP-TERM-02…05]`

No request body. Sets `status = terminated`, `terminated_on = today` (server date).

- **200** `{ "data": <employee> }` — returns the terminated record (the row still exists)
- **404** `not_found`
- **422** `already_terminated` — `terminated_on` unchanged
- **422** `validation_failed` — e.g. today is before `hire_date` (only possible with bad data)

---

## 4. Endpoints — Insights

All insight endpoints count **active employees only** and never aggregate salaries across countries.

### 4.1 `GET /api/v1/insights/countries` — headcount overview `[INS-HC-01]`

Every supported country is listed, including those with zero headcount, sorted by headcount
descending, then `country_code`.

**200**
```json
{
  "data": [
    { "country_code": "IN", "country_name": "India", "currency": "INR", "headcount": 3487 },
    { "country_code": "US", "country_name": "United States", "currency": "USD", "headcount": 2012 }
  ],
  "meta": { "total_headcount": 9503 }
}
```

### 4.2 `GET /api/v1/insights/countries/:country_code` — country summary `[INS-CTRY-01…10, INS-TITLE-01…03]`

`country_code` is case-insensitive (`in` → `IN`).

**200**
```json
{
  "data": {
    "country_code": "IN",
    "country_name": "India",
    "currency": "INR",
    "headcount": 3487,
    "salary": {
      "min":     { "amount": "450000.00",  "currency": "INR" },
      "max":     { "amount": "9800000.00", "currency": "INR" },
      "average": { "amount": "2310455.82", "currency": "INR" },
      "median":  { "amount": "1950000.00", "currency": "INR" }
    },
    "job_titles": [
      {
        "job_title": "Account Executive",
        "department": "Sales",
        "headcount": 212,
        "salary": {
          "min":     { "amount": "600000.00",  "currency": "INR" },
          "max":     { "amount": "2100000.00", "currency": "INR" },
          "average": { "amount": "1240512.40", "currency": "INR" }
        }
      }
    ]
  }
}
```

- `job_titles` lists **only titles with at least one active employee** in the country, sorted by
  `job_title`. Titles absent from the list have no data; the UI renders them from `/meta` with "—".
- Supported country with no active employees → **200** with `headcount: 0`, every `salary` value
  `null`, and `job_titles: []` `[INS-CTRY-04]`.
- **404** `country_not_supported` for an unknown code (e.g. `ZZ`) `[INS-CTRY-06]`.

---

## 5. Endpoint — Reference data

### 5.1 `GET /api/v1/meta`

Static reference data for forms and filters (from `config/countries.yml`, `config/job_titles.yml`).

**200**
```json
{
  "data": {
    "countries": [
      { "code": "IN", "name": "India", "currency": "INR", "exponent": 2 },
      { "code": "JP", "name": "Japan", "currency": "JPY", "exponent": 0 }
    ],
    "job_titles": [
      { "title": "Software Engineer", "department": "Engineering" }
    ],
    "departments": ["Design", "Engineering", "Finance", "HR", "Product", "Sales"],
    "employment_types": ["full_time", "part_time", "contract"],
    "statuses": ["active", "terminated"]
  }
}
```

---

## 6. Out of scope (v1)
Authentication/authorisation, rate limiting, bulk endpoints, CSV export, reactivation,
hard delete (GDPR erasure), FX conversion, compa-ratio and tenure insights.

**Known limitation:** the `q` search ignores case for ASCII letters only, so `é` doesn't match `É`
(SQLite `LIKE`).

Errors raised before a controller runs (malformed query strings or paths, unknown API
versions) and unexpected 500s use Rails' default responses: correct status, no details in
production, but not the envelope.
Future options, not planned:
- A production-only exceptions_app for /api paths, so API clients always get the envelope
  (development keeps debug pages). Worth it once the API has external clients.
- Custom public/400.html, 404.html and 500.html, so browser users see a branded page
  instead of Rails' default.
