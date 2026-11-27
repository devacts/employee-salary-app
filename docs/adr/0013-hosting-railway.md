# 0013 — Hosting on Railway with a persistent volume

Status: Accepted

## Context
SQLite needs a persistent disk (0002). Free tiers with ephemeral filesystems
(e.g. Render free web services) lose the database on restart/redeploy.

## Decision
- Deploy the Rails 8 generated Dockerfile (extended with the frontend build) to Railway.
- Mount a volume at Rails `storage/`; production DB path points there.
- Single instance.
- Seeding is a one-off command run after the first deploy, not part of every deploy.

## Consequences
- Simple git-push deploys; one service.
- Free trial/low-cost plan; idle sleep possible on the free plan (cold start in demo — warm it first).
- Volume backups are manual for v1 (note as a production-readiness gap).

## Alternatives considered
- Fly.io + volume — equally good technically; needs a payment method.
- Kamal + VPS — Rails-native, but server setup cost too high for the time box.
- Render — needs paid instance + disk for SQLite.
