# Analytics

## Principles

1. **Product analytics, not surveillance** — no ad SDKs, no cross-app tracking.
2. No PII in events (no email, name, free text, precise location).
3. Client buffer + allow-listed event names only
   (`mobile/lib/core/analytics.dart`); unknown events dropped.
4. User-controlled: Profile → Analytics toggle (default on, off for EU
   unless consented — CMP P1).
5. Aggregates power the dashboard recommendations (`docs/ADMIN_DASHBOARD.md`).

## Event allow-list (MVP)

| Event | Trigger | Properties (all safe) |
|---|---|---|
| `auth_login` / `auth_register` / `auth_guest` | auth flows | method: password/google/guest |
| `onboarding_step` | each step | `step` (1–6), `skipped` |
| `onboarding_complete` | finish | `plan_count`, `equipment_count` |
| `library_open` | tab shown | — |
| `exercise_open` | detail opened | `slug`, `source` (list/search/anatomy) |
| `tutorial_open` / `tutorial_complete` | tutorial | `slug`, `category` |
| `workout_start` / `workout_finish` | session lifecycle | `plan_id`, `duration_s`, `set_count` (volume server-computed) |
| `anatomy_select_muscle` | bridge event | `slug` |
| `paywall_view` / `paywall_click` | paywall | `reason`, `plan` |
| `subscription_change` | status refresh | `premium`, `source` (never price) |
| `profile_update` | edits | `fields` (names only) |

Funnel focus: register → onboarding → first workout (D1 activation);
tutorial → workout start (content effectiveness).

## Transport

- `AnalyticsSink` interface: buffer (≤ 50 events / 30 s) → POST to
  `v1/analytics/events` edge function (schema-validated, rate-limited,
  strips IPs beyond /24 for storage).
- Offline: events persist in local cache, flushed on foreground.
- Debug logging in profile (dev mode) shows the queue — auditable by users.

## Storage (post-MVP schema sketch)

`analytics_events(id, user_id nullable, name, props jsonb, session_id,
created_at)` with 13-month retention job and RLS: no client read; admin
aggregate views only.

## Dashboards

- Admin **Overview**: counts computed live (users, 7d workouts, published
  content, premium attach) — no third-party analytics vendor.
- Growth metrics (activation, retention, funnel) — SQL views P1.

## Verification

- Allow-list enforced by unit test (unknown event never emitted).
- Edge schema rejects unknown event names (tested edge-side P1).
- Privacy review: event table above doubles as the inventory for
  `docs/DATA_PRIVACY.md`.
