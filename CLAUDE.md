# CLAUDE.md — working agreement for this repo

Salary management tool for an HR Manager (~10k employees, many countries).
Rails 8 API (`/api/v1`) + React/Vite/TypeScript in `frontend/`, served from Rails `public/`. SQLite.

## Source of truth — read before working
- `docs/spec/product.md` — acceptance criteria with IDs (e.g. `EMP-CREATE-03`). Work is scoped by ID.
- `docs/spec/api.md` — the API contract. Match it exactly (status codes, envelope, error codes).
- `docs/adr/` — accepted decisions. **Do not contradict an ADR.** If one seems wrong, stop and
  propose an ADR change instead of working around it.
- Never edit `docs/spec/` or `docs/adr/` unless explicitly asked.

## TDD is mandatory
1. Write the failing test(s) first, named with the acceptance ID: `it "EMP-CREATE-03: ..."`.
2. Run them and show the failure. It must fail for the *right reason* (assertion or missing
   behaviour), not a typo or load error you introduced.
3. **Stop and wait for review of the tests** before implementing, unless told to continue.
4. Write the minimal implementation to pass. Run the tests.
5. Refactor with tests green. Run the full suite and linters.
6. Never weaken, skip or delete a test to make it pass. Never change an assertion's expected value
   without saying why.

## Commands
- Backend tests: `bin/rspec` (single file: `bin/rspec spec/path_spec.rb:LINE`)
- Lint: `bin/rubocop` · Security: `bin/brakeman --no-pager`
- Frontend (in `frontend/`): `npm test -- --run`, `npm run lint`, `npm run build`
- Dev: `bin/rails s` (port 3000) and `npm run dev` in `frontend/` (Vite proxies `/api`)

## Backend conventions
- Thin controllers: params → model / query object → serializer. No business logic in controllers.
- Insights live in `app/queries/salary_insights/` as query objects returning plain values.
- Explicit serializers (plain Ruby classes); never render models directly.
- One error envelope for all errors raised in API controllers, via `rescue_from` in the base API
  controller. Errors raised before a controller runs use Rails' defaults (api.md §6).
- No `default_scope`. Use explicit scopes (`Employee.active`).
- Use `Date.current` / `Time.current`, never `Date.today` / `Time.now`.

## Money — the rules that must never break (ADR 0003)
- Salaries are **integer minor units** (`salary_minor`). Currency + exponent come from the country registry.
- **No floats anywhere in the money path**: no `to_f`, no SQL `AVG`, no JSON numbers for amounts,
  no `parseFloat`/`Number()` on amounts in the frontend.
- Averages: integer `SUM`/`COUNT` from SQL, exact division in Ruby (`Rational`/`BigDecimal`),
  `round(half: :even)` to the minor unit. Same for even-count medians.
- API amounts are decimal **strings**; reject JSON numbers for `salary` input.
- Never hard-code `100` as the minor-unit factor — use the currency exponent (JPY is 0).

## Tests
- RSpec + FactoryBot + shoulda-matchers. Frontend: Vitest + React Testing Library + MSW.
- Deterministic: freeze time (`travel_to`) wherever dates matter; no unseeded randomness; no network.
- Factories use fixed, valid defaults; tests set only the attributes they care about.
- Test behaviour from the outside (request specs, user-visible UI), not private methods.
- Keep the suites fast (< 10 s each).

## Dependencies & scope
- **Do not add gems or npm packages without asking first.** Say what and why.
- Build only what the acceptance IDs in the current task require. No speculative abstractions,
  no extra endpoints, no features from "Next steps".
- Keep diffs small and focused on the task.

## Git
- Do not commit unless asked. When asked, use conventional commits (`test:`, `feat:`, `refactor:`,
  `chore:`, `docs:`) and reference acceptance IDs in the body.
- Never commit secrets (`config/master.key`, `.env`).
