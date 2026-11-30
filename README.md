# Salary Management Tool

Work in progress.

Spec: docs/spec/product.md · API: docs/spec/api.md · Decisions: docs/adr/

## Seed data

`bin/rails db:seed` **replaces all employees** with 10,000 generated ones (ADR 0009).
In production it runs only when forced: `FORCE_SEED=1 bin/rails db:seed`.

The name lists in `db/seeds/data/` are not the files the brief refers to (requested from the
recruiter, not yet received). They were generated with an AI assistant (Claude) as common
given names and surnames from the nine seeded countries, in ASCII letters only.

## Deploy

One Docker image serves the API and the React app, hosted on Railway (ADR 0001, 0013).

1. Create a Railway service from this repository. It builds the `Dockerfile`.
2. Attach a volume to the service, mounted at `/rails/storage`. The SQLite databases live there.
3. Set the service variables:
   - `RAILS_MASTER_KEY`: the contents of `config/master.key` (never commit it).
   - `RAILWAY_RUN_UID=0`: the image runs as a non-root user, which cannot write to the
     Railway volume.
4. Deploy, then generate a public domain with target port `80`. The first boot creates the
   database and does **not** seed it.
5. Seed **once**, in a shell inside the running service (`railway ssh`):

       FORCE_SEED=1 bin/rails db:seed

   This replaces all employees with 10,000 generated ones, so don't repeat it on later deploys.

There is no authentication in v1: anyone with the URL can view and change the data.

To run the production image locally:

    docker build -t employee_salary_app .
    RAILS_MASTER_KEY="$(cat config/master.key)" docker run -d --name salary -p 8080:80 \
      -e RAILS_MASTER_KEY -v salary_storage:/rails/storage employee_salary_app
    docker exec -e FORCE_SEED=1 salary bin/rails db:seed

The app is then at http://localhost:8080.

* Ruby version
* System dependencies
* Configuration
* Database creation
* Database initialization
* How to run the test suite
* Services (job queues, cache servers, search engines, etc.)
