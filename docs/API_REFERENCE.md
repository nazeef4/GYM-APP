# API Reference

FlexAnatomy's backend surface: Supabase PostgREST endpoints, RPCs, Edge
Functions, the mobile↔WebView bridge, and the RevenueCat webhook. This is the
authoritative contract; `tools/db-tests` and `tools/edge-tests` enforce it.

## Conventions

- Base URL: `https://<project>.supabase.co`
- All requests carry `Authorization: Bearer <access_token>` (anonymous or user).
- Errors: `{ "code": "...", "message": "...", "details": "..." }` (PostgREST) or
  `{ "error": "..." }` (Edge Functions). HTTP status is authoritative.
- Timestamps: ISO-8601 UTC. IDs: UUID v4.
- **Entitlement truth is server-side only.** Clients read
  `GET /v1/subscriptions/status`; they never set premium flags.

## Authentication

| Endpoint | Method | Auth | Notes |
|---|---|---|---|
| `/auth/v1/signup` | POST | anon | email+password; DB trigger bootstraps profile+preferences |
| `/auth/v1/token?grant_type=password` | POST | anon | login → access/refresh JWT (900s / 30d) |
| `/auth/v1/token?grant_type=refresh_token` | POST | anon | silent refresh (handled by supabase_flutter) |
| `/auth/v1/logout` | POST | user | global logout |

JWT claims: `sub` (user id), `role` = `authenticated`. RLS policies use
`auth.uid()`; `is_admin()` (security definer) gates admin reads.

## PostgREST tables (client-visible)

Read access is `SELECT`-only for reference data; user data is owner-scoped.
Full policy matrix: `docs/DATABASE_ERD.md` + `supabase/migrations/0001_init.sql`.

| Resource | Read | Write | Notes |
|---|---|---|---|
| `profiles` | own | own | `id = auth.uid()`; PII scrubbed on delete |
| `exercises`, `muscles`, `muscle_groups`, `body_regions`, `equipment`, `achievements`, `templates` | public | none (admin only) | soft-deleted rows invisible |
| `exercise_steps`, `exercise_tutorials`, `exercise_muscles`, `exercise_equipment`, `tutorial_videos`, `exercise_history` | public (published parent) | none | joined through parent status |
| `muscle_mesh_mappings` | public | none | 3D tap resolution |
| `workout_plans` | own (public flag → all) | owner | template flag → role `template` |
| `workout_plan_exercises` | via plan | plan owner | ordered; unique (plan, position) |
| `workout_sessions`, `workout_set_entries` | owner | owner | session id required on sets |
| `user_measurements`, `user_favorites`, `user_preferences`, `onboarding_progress`, `notification_preferences` | owner | owner | preferences have `limitations text` |
| `workout_exercise_history` | owner | — | written by `complete_session` |
| `subscriptions`, `subscription_events`, `user_entitlements` | **none** | **none** | server-only (edge functions + service role) |
| `admin_users`, `audit_logs` | **none** | **none** | admin console reads via service role |
| `push_subscriptions` | owner | owner | device tokens |
| `content_versions` | public for published | none | reviewer audit trail |

## RPCs (Postgres functions)

### `muscle_exercises(p_muscle_slug text) → setof exercises`
Exercises linked to a muscle (any role), `status='published'`, not deleted,
ordered by popularity. Returns flat exercise columns (no join arrays).
Used by the anatomy detail sheet.

### `complete_session(p_session_id uuid) → workout_sessions`
- **42501 unless** caller owns the session.
- Computes `total_volume_kg = Σ(reps × weight_kg)` over **non-warmup** sets,
  `total_set_count`, snapshot of exercised muscles; sets `status='completed'`,
  `completed_at=now()`; inserts `workout_exercise_history` per exercise.
- Idempotent: re-running a completed session returns the row unchanged.
- Volume formula is canonical (mirrored in Dart `VolumeCalculator`).

## Edge Functions

| Function | Method | Auth | Purpose |
|---|---|---|---|
| `revenuecat-webhook` | POST | RevenueCat signature (`Authorization` header = shared secret, or `sha256=<hmac>` over raw body) | Idempotent (`event_id` PK) write of `subscription_events` + `user_entitlements` |
| `users-delete` | POST | user JWT (own account) or admin (`editor`/`owner` for others) | GDPR account deletion: PII scrub, content soft-delete, session revoke |

Webhook event mapping (tested in `tools/edge-tests`):

| RevenueCat type | `user_entitlements.active` |
|---|---|
| `INITIAL_PURCHASE`, `RENEWAL`, `UNCANCELLATION`, `NON_RENEWING_PURCHASE` | true |
| `CANCELLATION` | true until `expiration_at_ms` passes |
| `EXPIRATION` | false |

### Client subscription status (implemented by repo, exercised in CI)

`GET /v1/subscriptions/status` → `{ premium: boolean, expires_at: string|null,
will_renew: boolean, product_id: string|null, source: 'server' }`.
Cached client-side ≤ 24 h (TTL), revalidated on app foreground.

## Mobile ↔ WebView bridge (v1.0)

Transport:
- Flutter → JS: `window.__flexReceive(<json string>)` (double-encoded; JS parses).
- JS → Flutter: `window.FlexAnatomyBridge.postMessage(<json string>)`.

Limits: payload ≤ **8192 bytes** both directions; unknown event/command names
are rejected; asset URLs must be `https://` without `..`; slugs match
`^[a-z0-9_-]{1,80}$`.

Commands: `init`, `selectMuscle`, `clearSelection`, `setMultiSelect`,
`setView`, `resetCamera`, `loadExerciseModel`, `playExercise`,
`pauseExercise`, `replayExercise`, `setSpeed`, `setCameraPreset`, `setQuality`.

Events: `bridgeReady`, `muscleSelected`, `muscleDeselected`,
`selectionCleared`, `cameraChanged`, `animationState`, `modelLoaded`,
`error`, `fallback`.

Error codes: `webgl_unavailable`, `model_load_failed`, `invalid_command`,
`bridge_not_ready`, `payload_too_large`.

Full narrative + authoring rules: `docs/ANATOMY_3D.md`.

## Analytics ingestion (planned)

`POST /v1/analytics/events` (edge function, schema-validated, rate-limited) —
buffered client events with the allow-list in `mobile/lib/core/analytics.dart`.
No PII in event payloads (see `docs/ANALYTICS.md`).
