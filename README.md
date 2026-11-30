# Salary Management Tool

Work in progress.

Spec: docs/spec/product.md · API: docs/spec/api.md · Decisions: docs/adr/

## Seed data

`bin/rails db:seed` **replaces all employees** with 10,000 generated ones (ADR 0009).
In production it runs only when forced: `FORCE_SEED=1 bin/rails db:seed`.

The name lists in `db/seeds/data/` are not the files the brief refers to (requested from the
recruiter, not yet received). They were generated with an AI assistant (Claude) as common
given names and surnames from the nine seeded countries, in ASCII letters only.

* Ruby version
* System dependencies
* Configuration
* Database creation
* Database initialization
* How to run the test suite
* Services (job queues, cache servers, search engines, etc.)
* Deployment instructions
