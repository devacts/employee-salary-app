# 0006 — Job title as a validated string; lookup table deferred

Status: Accepted

## Context
"Average salary for a job title in a country" only works if titles are consistent
("SDE" vs "Software Engineer" would split the average). A normalised `job_titles`
table is the long-term answer, but adds CRUD, joins and UI before the core is working.

## Decision
- v1: `job_title` is a string column, validated against a single allowed list
  (`config/job_titles.yml`, shared by the model, the seeder and `GET /api/v1/meta`).
- Each title maps to exactly one department; `department` is set from the title.
- The UI uses a select, never free text.

### v1 job titles

| Department  | Job titles |
|-------------|------------|
| Engineering | Software Engineer, Senior Software Engineer, Staff Software Engineer, Engineering Manager, QA Engineer |
| Product     | Product Manager, Senior Product Manager |
| Design      | Product Designer |
| Sales       | Account Executive, Sales Manager |
| HR          | HR Business Partner |
| Finance     | Financial Analyst |

## Consequences
- Consistent grouping from day one, minimal scope.
- Renaming a title is a data migration, not an admin action.

## Next step (planned, after the core app)
Extract `job_titles` (and `departments`) tables with a foreign key; migrate existing strings.
This will appear as its own commit series to show the evolution.
