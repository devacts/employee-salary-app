# 0010 — REST API shape: versioning, pagination, errors

Status: Accepted

## Decision
- Namespace `/api/v1`. Resource-oriented REST.
  - `GET    /employees` — `q` (name/email search), `country_code`, `job_title`, `status`,
    `page`, `per_page` (default 25, max 100), `sort` (allow-listed fields)
  - `GET    /employees/:id`
  - `POST   /employees`
  - `PATCH  /employees/:id` — 422 `employee_terminated` if terminated (0004)
  - `DELETE /employees/:id` — terminates, returns 200 with the terminated record;
    422 `already_terminated` if already terminated (0004)
  - `GET    /insights/countries` — headcount per country (no cross-currency salary aggregates)
  - `GET    /insights/countries/:country_code` — summary + per-title breakdown;
    **404** `country_not_supported` for an unknown code (the resource doesn't exist)
  - `GET    /meta` — supported countries (currency, exponent), job titles, departments, employment types
- **Pagination**: offset-based with `meta: { page, per_page, total_count, total_pages }`.
  Keyset pagination is unnecessary at 10k rows.
- **Money**: always `{ "amount": "<decimal string>", "currency": "<ISO 4217>" }` in responses;
  a decimal string in requests (0003). Never JSON numbers for money.
- **Errors**: one envelope for every error returned by the API's controllers:
  `{ "error": { "code": "validation_failed", "message": "...", "details": { "field": ["..."] } } }`
  - 400 malformed params, 404 not found, 422 validation / business rule.
  - Codes used: `bad_request`, `invalid_param`, `validation_failed`, `not_found`,
    `country_not_supported`, `employee_terminated`, `already_terminated`.
- **Currency safety in the API**: `sort=salary` requires a `country_code` filter; changing an
  employee's country requires a salary in the same request (0003).
- Full contract: `docs/spec/api.md`.
- **Serialization**: explicit serializer objects (no `to_json` on models).

## Consequences
- Predictable contract for the UI and tests; request specs assert the envelope and codes.
- Write `docs/spec/api.md` from this before implementation.

## Amendment (2026-11-29)
The envelope covers errors raised in API controllers. Errors raised before a controller runs
(malformed query strings or paths, unknown API versions) and unexpected 500s use Rails' default
responses: correct status, no details in production. A custom exceptions_app was considered and
deferred: the only client is our own frontend, which never sends such requests.

Future options, not planned:
- A production-only exceptions_app for /api paths, so API clients always get the envelope
  (development keeps debug pages). Worth it once the API has external clients.
- Custom public/400.html, 404.html and 500.html, so browser users see a branded page
  instead of Rails' default.
