# Performance Budgets & Targets

## Mobile (release, mid-range Android as baseline:4 GB / 6 cores)

| Metric | Budget | How held |
|---|---|---|
| Cold start to interactive | ≤ 2.5 s | splash holds only on auth resolve; no blocking network before shell |
| Frame time (scroll) | ≤ 16 ms p95 | const widgets, keys, no rebuild storms (Riverpod scoped providers) |
| App size (Android APK) | ≤ 40 MB | WebView bundle shared assets (~5 MB); no video in binary |
| Memory (anatomy scene) | ≤ 350 MB | quality tiers: low/standard/high (see below) |
| Battery (30 min anatomy browsing) | < 8% drain | animation pauses on background (`dispose` cancels RAF/loops) |
| API list fetch p95 | ≤ 500 ms | PostgREST + indexes (see ERD), pagination (20–50/page) |
| Offline cold start | ≤ 1.5 s | `local_cache` TTL read; graceful `AsyncView` errors |

## Anatomy engine quality tiers (implemented)

| Tier | Trigger | Effect |
|---|---|---|
| `fallback` | no WebGL2 | 2D SVG atlas in Flutter (fully functional) |
| `low` | RAM < 2 GB or ≤ 2 cores | reduced pixel ratio, no shadows, stand-in body |
| `standard` | default | stand-in body + SSAO-lite off |
| `high` | ≥ 4 GB and ≥ 6 cores | full effects budget |

`dpr` clamped ≤ 2; renderer pauses on `visibilitychange`; texture budget
enforced before dispose/reload (quality manager).

## Web (admin)

| Metric | Budget |
|---|---|
| First Load JS (shared) | < 120 kB (actual: ~87 kB) |
| TTI (dashboard) | < 2 s on 4G |
| Lighthouse perf (target) | ≥ 90 |

Server components render data per request (`force-dynamic`); 100-row caps on
list queries prevent accidental O(n) pages.

## Database

- Indexes on every FK + hot filters (`profiles(email)`, `exercises(status, deleted_at)`,
  `workout_sessions(user_id, started_at)`, `subscription_events(event_id)` PK…).
- `complete_session` does one statement-set (CTE) — no N+1.
- Explain plan check before adding a policy on a large table.

## Load test scenario (P2, k6)

- 500 VU: 60% library browse, 25% workout write, 15% status polls.
- Pass: p95 API < 500 ms, error rate < 0.5%, webhook processing lag < 5 s.

## Regression guards

- anatomy bundle size: CI prints gzip size (597 kB raw / 153 kB gzip today).
- Admin First Load JS printed by every `next build`.
- Flutter: `flutter test --reporter expanded` timing in CI logs (trend, not gate).
