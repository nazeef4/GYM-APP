# Development Roadmap — FlexAnatomy

SDLC phases map: Discovery (M0) → Architecture (M0/M1) → UI/UX (M1) → Development (M1–M7) → QA (continuous, gate per milestone) → Staging (M8) → Production (M8) → Maintenance (post-launch).

**Gate rule:** a milestone is done only when its features are implemented, connected to the backend, covered by executed automated tests, verified, documented, and critical bugs resolved (per STRICT DEVELOPMENT INSTRUCTIONS §29).

---

## M0 — Discovery ✅ (documentation)
- PRD, SRS, personas, MVP definition, competitor scan → `docs/PRD.md`, `docs/SRS.md`
- Architecture, ERD, API spec, threat model → `docs/ARCHITECTURE.md`, `docs/DATABASE_ERD.md`, `docs/API_DOCUMENTATION.md`, `docs/THREAT_MODEL.md`
- UI/UX plan + design system spec → `docs/UI_UX_GUIDELINES.md`

**Exit criteria:** all M0 docs merged; assumptions logged.

## M1 — Foundation
**Build:** repo/CI skeleton · Flutter app shell (theme, router, design-system components) · Supabase schema migration (35 tables + RLS) · email/password + OAuth auth flow · onboarding wizard · environment config · GitHub Actions (fmt/analyze/test) · seed data (muscles, exercises).
**Files:** `mobile/lib/**`, `supabase/migrations/**`, `.github/workflows/ci.yml`, `docs/DATABASE_SCHEMA.md`.
**Tests:** Dart unit tests (auth repository, models), SQL migration applied on clean DB, widget tests for login/onboarding, RLS policy tests (authorized + unauthorized).
**Verify:** `flutter analyze` + `flutter test` in CI; migration runs on local Supabase.
**Docs:** QA_REPORT entry.

## M2 — Interactive anatomy
**Build:** Blender model + GLB export (asset pipeline doc) · Three.js scene (OrbitControls, raycaster, highlight shader) · Flutter WebView + validated bridge · muscle info sheet · exercise list per muscle · front/back/side views · camera reset · search muscle · quality tiers + WebGL fallback.
**Tests:** vitest (bridge schema, raycast→muscle mapping, quality manager), Flutter tests for bridge codec + anatomy provider, manifest integrity test.
**Verify:** Workflow A (tap biceps → highlight → exercises) on Android emulator + iOS simulator; performance pass on mid-range device.
**Docs:** THREE_JS_ARCHITECTURE.md, ASSET_PIPELINE.md.

## M3 — Exercise library
**Build:** exercise list/search/filter/sort screens · detail screen (all fields incl. steps, breathing, mistakes, safety) · favorites + recently viewed (offline-capable) · pagination · muscle→exercise mapping UI · premium gating flags.
**Tests:** filter/sort unit tests, repository tests with mocked Dio, widget tests for empty/error/skeleton states.
**Verify:** Workflow D partial (favorites persist, search suggestions).
**Docs:** API_DOCUMENTATION.md endpoints `/exercises*`.

## M4 — 3D animated tutorials
**Build:** per-exercise GLB animation clips · tutorial screen (play/pause/replay/speed/slow-mo/camera angles) · step-by-step content UI · premium gating for slow-mo & advanced cameras · content-version handling.
**Tests:** AnimationMixer state-machine tests, bridge command tests, Flutter controller tests.
**Verify:** Workflow B end-to-end.
**Docs:** ASSET_PIPELINE.md animation section.

## M5 — Workout management & tracking
**Build:** plan CRUD + suggested templates · session runner (sets/reps/weight/rest timer, pause/resume/finish) · history + calendar · PRs · volume calculation (documented formula) · offline recording + sync queue · dashboard analytics charts · body measurements.
**Tests:** volume/PR calculators, sync conflict resolution, rest-timer logic, widget tests for runner states, integration test Workflow C.
**Verify:** Workflow C end-to-end incl. offline→online sync.
**Docs:** volume formula in DATABASE_SCHEMA.md, TEST_PLAN.md.

## M6 — Monetization
**Build:** RevenueCat SDK wiring (Android/iOS) · offerings/paywall · purchase + restore · entitlement status provider (server-verified, TTL cache) · free/premium feature gates across library/tutorials/plans · subscription terms UI · webhook edge function with signature + idempotency tests.
**Tests:** webhook signature/replay/idempotency tests, entitlement provider tests, paywall widget tests, sandbox purchase test cases (documented, executed on device).
**Verify:** Workflow E in App Store/Play sandboxes.
**Docs:** DEPLOYMENT_GUIDE.md store config, QA_REPORT.

## M7 — Administration
**Build:** Next.js admin app · login + MFA · RBAC (viewer/editor/owner) · user/muscle/exercise/media/tutorial/subscription modules · analytics overview · announcements · audit log viewer · `admin-api` edge function (server-side authz + audit rows).
**Tests:** RBAC tests (each role × each route), admin API integration tests, UI unit tests; `npm run build` green.
**Verify:** Workflow F (normal user rejected by admin routes/API).
**Docs:** API_DOCUMENTATION.md admin section, SECURITY_POLICY.md.

## M8 — Production readiness
**Build:** security audit vs THREAT_MODEL checklist · performance profiling on physical devices · staging deployment + beta tracks · store submissions (AAB/IPA, privacy labels, subscription products) · monitoring dashboards · backup/PITR verification · rollback rehearsal · release notes.
**Exit criteria:** Workflow A–H all pass; QA_REPORT shows executed suites green; both store submissions prepared; monitoring alerts live.
**Docs:** RELEASE_NOTES.md, INCIDENT_RESPONSE.md, QA_REPORT.md final.

---

## Continuous
- Weekly dependency updates + Dependabot triage
- Content review cycles with qualified fitness professionals (tutorial copy)
- Crash/error burn-down reviewed weekly (Crashlytics/Sentry)
