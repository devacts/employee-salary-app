# 0011 — Testing strategy and TDD workflow

Status: Accepted

## Context
Brief: meaningful unit tests, fast, deterministic, easy to understand; TDD is mandatory.

## Decision
- **Backend (RSpec)**
  - Model specs: validations, scopes, `full_name`, status transitions.
  - Query object specs: insights against tiny hand-computed fixtures (exact expected numbers).
  - Seeder specs: count, determinism (same seed ⇒ same rows), distribution sanity, constraints.
  - Request specs: contract per endpoint (status codes, envelope, pagination, filters).
  - FactoryBot for data; shoulda-matchers for declarative validation specs.
- **Frontend (Vitest + React Testing Library + MSW)**
  - Behaviour tests from the user's view: forms, validation messages, terminate confirmation,
    filters, insight rendering & empty states. No snapshot tests.
- **Determinism**: no real time (freeze/travel), no random without a seed, no network.
- **Speed budget**: full backend suite < 10 s, frontend < 10 s (measure and record).
- **Workflow**: each acceptance criterion in `docs/spec/product.md` becomes a failing test first.
  Commits show red → green → refactor (`test:` then `feat:`/`refactor:`, or small combined cycles).
- **CI**: GitHub Actions runs rubocop, rspec, eslint, vitest on every push.

## Consequences
- Commit history demonstrates TDD rather than claiming it.
- End-to-end browser tests (Playwright) deliberately skipped for time; one smoke E2E is a next step.
