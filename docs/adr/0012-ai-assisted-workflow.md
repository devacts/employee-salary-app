# 0012 — AI-assisted, spec-driven development workflow

Status: Accepted

## Context
AI use is mandatory; reviewers care *how* it is used and whether correctness is maintained.

## Decision
- Tool: Claude Code (single agent tool, used deliberately rather than a tool zoo).
- **Spec first**: `docs/spec/product.md` (acceptance criteria) and `docs/spec/api.md`
  are written and reviewed by me before code; the agent works from them.
- **`CLAUDE.md`** in repo root encodes the rules:
  - write the failing test first and show it failing; then minimal implementation; then refactor
  - thin controllers, logic in models / query objects / service objects
  - no new gems or npm packages without asking
  - follow ADRs; propose a new ADR rather than silently changing a decision
- **Human in the loop**: I review every diff, own design decisions, and reject or correct
  AI output where it drifts — corrections are logged.
- **Prompt log**: `docs/ai/prompts.md` — key prompts, what was accepted, what was corrected and why.

## Consequences
- Reviewers can trace spec → test → code → commit, and see where judgement overrode the AI.
