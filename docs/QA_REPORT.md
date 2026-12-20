# QA Report

_Last updated: 2026-12-19 · Branch `arena/1f8e18a2-gym-app`_

Honest reporting rule (master prompt): **a test counts only if it was
actually executed**, with its real output below.

## 1. Executed in this environment ✅

| Suite | Command | Result |
|---|---|---|
| DB schema/seed/RLS/RPC (T1–T4) | `cd tools/db-tests && npm test` | **43 passed / 0 failed** (exit 0) |
| anatomy-3d type-check | `cd anatomy-3d && npx tsc --noEmit` | **clean** (0 errors) |
| anatomy-3d unit tests | `cd anatomy-3d && npm test` | **56 passed / 0 failed** |
| anatomy-3d production build | `cd anatomy-3d && npm run build` | ✅ dist 597 kB raw / 153 kB gzip + 46 kB lazy GLTF chunk |
| Asset sync check | `bash tools/sync-web.sh` | ✅ `mobile/assets/web/anatomy/` matches build |
| Edge logic (webhook/auth/idempotency) | `cd tools/edge-tests && npm test` | **15 passed / 0 failed** |
| Admin RBAC + validation | `cd admin && npm test` | **21 passed / 0 failed** |
| Admin production build | `cd admin && npm run build` | ✅ 10 routes + 3 API handlers, type-checked |

**Totals executed: 135 automated tests green + 2 production builds.**

### Notable coverage from executed suites

- RLS both sides: owner allowed, cross-user denied; zero-policy tables
  (`subscriptions`, `subscription_events`, `user_entitlements`,
  `admin_users`, `audit_logs`) invisible and non-insertable to clients;
  draft content hidden from users, visible to admins; `is_admin()` cannot be
  self-granted; auth trigger bootstraps profile+preferences.
- RPCs: `muscle_exercises` filter; `complete_session` 42501 for non-owners,
  volume = 3×8×60 = **1440** kg, idempotent re-complete, unique history row.
- Bridge: payload caps, command/event allow-lists, slug & URL traversal
  rejection, stand-in ↔ seed parity (26 muscles / 39 meshes).
- Admin: viewer/editor/owner/suspended matrix incl. hierarchy property;
  no mass-assignment; secret redaction; self-suspend guard (source-level).
- Webhook: purchase/renewal/expiration mapping, grace-period semantics,
  non-UUID rejection, constant-time compare.

## 2. Authored but NOT executed in this environment ⚠️

| Suite | Why not run | Where it runs |
|---|---|---|
| `mobile/test/*.dart` (5 files: models, bridge codec, design system incl. WCAG contrast, auth flow, exercise filters) | **Flutter/Dart SDK unavailable in this sandbox** — pub.dev and storage.googleapis.com are blocked, so the SDK cannot be installed (PRD assumption A-003) | GitHub Actions `.github/workflows/mobile.yml` (`flutter analyze` + `flutter test`) |
| `flutter analyze` | same | CI |
| `flutter build` | same | CI (`android-apk` job on main) |

These tests are written against pinned APIs and reviewed for compile-safety,
but **they have not been executed — they are not claimed as passing.** First
CI run may surface fixups; budget a follow-up.

## 3. Environment limitations (why)

- Allowed network hosts: github.com, codeload.github.com, api.github.com,
  registry.npmjs.org, pypi.org, files.pythonhosted.org → Node ✅, Flutter ❌,
  Deno (edge runtime) ❌ (edge logic tested via Node-compatible pure core).
- Supabase platform (deploy, functions, auth) requires a live project —
  connection app is available but deployment targets user-owned projects;
  migrations are verified against real Postgres semantics via PGlite.

## 4. Manual QA checklist (pre-release, device)

- [ ] Fresh install → register → 6-step onboarding → dashboard
- [ ] Anatomy: tap muscles, multi-select, exercise animation, low-end device
      fallback (no WebGL2 → atlas)
- [ ] Library search/filter/favorites; detail → tutorial → add to plan
- [ ] Plans: create/edit/reorder; start session; log sets; rest timer;
      finish → volume appears in history
- [ ] Paywall: offerings, purchase (sandbox), restore, renewal copy
- [ ] Profile: edit, measurements chart, notification prefs, sign out, delete
      account (verify PII scrub), GDPR export
- [ ] Offline: airplane mode — cache reads + graceful errors
- [ ] Accessibility: TalkBack path (docs/ACCESSIBILITY.md §checklist)
- [ ] Admin: viewer cannot edit (403 + audit row), editor publishes, owner
      suspends, audit log shows all three

## 5. Known gaps (tracked in ROADMAP)

1. Flutter suites pending first CI execution (§2).
2. E2E against local Supabase stack — P1.
3. Production GLB model — stand-in body shipped (A-002), parity-locked.
4. RevenueCat live sandbox purchase — needs store accounts (A-003).
5. Certificate pinning deferred (SECURITY_POLICY §8).
