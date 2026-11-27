# 0001 — Single deployable: Rails API serving the built React app

Status: Accepted

## Context
The brief needs a backend and a React UI, deployed and demoable within ~12 hours,
by one engineer. Two separately deployed apps add CORS, two pipelines, two URLs
and environment wiring, with no benefit for a single-team internal tool.

## Decision
- Rails 8 in API mode (`/api/v1/*`) and a Vite + React + TypeScript app in `frontend/`.
- In production, the Vite build output is copied into Rails `public/`; Rails serves
  static assets and falls back to `index.html` for client-side routes.
- In development, Vite dev server proxies `/api` to Rails (no CORS config needed).

## Consequences
- One Docker image, one deploy, one URL. No CORS.
- Frontend and backend are released together (acceptable — same team, same cadence).
- Build step must run `npm ci && npm run build` before asset copy — documented in Dockerfile.
- If the UI later needs independent scaling/CDN, split it out; the API boundary
  (`/api/v1`) already makes that cheap.

## Alternatives considered
- Separate frontend host (Vercel/Netlify) + API host — rejected: more moving parts.
- Rails views + Hotwire — rejected: brief requires React/Next.js.
- Inertia.js — viable, but adds a less familiar layer for reviewers; plain JSON API is clearer.
