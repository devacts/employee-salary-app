# 0004 — Soft delete via employment status

Status: Accepted

## Context
"Delete employee" in HR almost always means the person left. HR records are
retained for payroll, audit and legal reasons; hard deletes lose history and
make reports non-reproducible.

## Decision
- `status` column: `active` | `terminated` (Rails enum backed by a string, DB CHECK constraint).
- `terminated_on` date, set when terminated; NULL while active (DB CHECK enforces the pairing).
- `DELETE /api/v1/employees/:id` **terminates** the employee; it does not remove the row.
- Explicit `Employee.active` scope. **No `default_scope`** (hidden scoping causes surprising
  queries, breaks `unscoped` reasoning and associations).
- All salary insights count **active employees only**.
- Employee list shows active employees by default, with a status filter to include terminated.
- **Terminated records are read-only**: `PATCH` on a terminated employee → 422 `employee_terminated`.
  Reason: changing a leaver's pay or title rewrites history; reactivation is a separate future action.
- **Re-terminating is an error**: `DELETE` on an already-terminated employee → 422 `already_terminated`,
  `terminated_on` unchanged. Reason: an explicit error surfaces double-submits and stale UIs instead of
  hiding them; the client can treat it as "already done".

## Consequences
- History preserved; terminating is reversible in principle.
- A terminated employee still holds their unique email → rehire = reactivate the existing
  record (next step), not create a duplicate.
- Every query that should exclude leavers must say so explicitly — covered by tests.
- DELETE is not idempotent by design; the UI hides "Terminate" for terminated employees.

## Next steps
- Reactivation / rehire flow.
- Permanent delete / anonymisation workflow for GDPR right-to-erasure requests,
  with an audit trail of who erased what and when.
