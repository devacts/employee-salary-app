---
description: Run one TDD cycle for the given acceptance criteria IDs
argument-hint: <acceptance IDs, e.g. EMP-CREATE-02 EMP-CREATE-03>
---

Run a TDD cycle for: $ARGUMENTS

1. Read those IDs in `docs/spec/product.md`, the relevant parts of `docs/spec/api.md`,
   and any ADRs they reference. Follow `CLAUDE.md`.
2. List the test cases you will write (one line each, prefixed with the ID) and which spec
   files they go in. Note any ambiguity in the spec instead of guessing.
3. Write only the tests. Run them. Show the failing output and confirm each fails for the
   right reason.
4. **Stop here and wait for my review.**
5. After I approve: implement the minimum to make them pass, run them, then refactor.
6. Run the full backend (or frontend) suite and linters. Report results.
7. Propose commit messages: one `test:` commit for the tests and one `feat:`/`refactor:` commit
   for the implementation, each referencing the IDs. Don't commit unless I say so.
