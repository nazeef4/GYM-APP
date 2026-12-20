# FlexAnatomy — 3D Gym & Fitness Application

A production-oriented, cross-platform (Android + iOS) fitness application built with **Flutter**, featuring an interactive **3D human anatomy explorer** (Three.js/WebGL rendered inside a managed WebView), a searchable exercise library, 3D animated exercise tutorials, workout planning & tracking, and a freemium subscription model backed by **Supabase**.

---

## Repository layout

```
GYM-APP/
├── README.md · CONTRIBUTING.md
├── docs/                      ← full documentation set (see docs/README.md index)
│   ├── ARCHITECTURE.md  ROADMAP.md  PRD.md
│   ├── DATABASE_ERD.md  UI_UX_GUIDELINES.md  DESIGN_SYSTEM.md
│   ├── API_REFERENCE.md  SECURITY_POLICY.md  DATA_PRIVACY.md
│   ├── MONETIZATION.md  RELEASE_MANAGEMENT.md  OPERATIONS_RUNBOOK.md
│   ├── TESTING_STRATEGY.md  PERFORMANCE.md  ACCESSIBILITY.md
│   ├── ANATOMY_3D.md  CONTENT_PIPELINE.md  NOTIFICATIONS.md
│   ├── ANALYTICS.md  ADMIN_DASHBOARD.md  QA_REPORT.md
├── mobile/                    ← Flutter app (Android + iOS)
│   ├── lib/design|data|core|app|features   test/
│   └── assets/web/anatomy/    ← built WebView bundle (tools/sync-web.sh)
├── anatomy-3d/                ← Three.js engine + bridge (TypeScript, vitest)
├── admin/                     ← Next.js admin console (RBAC, audited)
├── supabase/
│   ├── migrations/0001_init.sql (35 tables, RLS, RPCs)
│   ├── seed.sql               ← 36 published exercises, muscles, equipment
│   └── functions/             ← revenuecat-webhook, users-delete (Deno)
├── tools/
│   ├── db-tests/              ← PGlite harness (schema/seed/RLS/RPC)
│   ├── edge-tests/            ← webhook logic tests (Node/vitest)
│   └── sync-web.sh            ← anatomy build → Flutter assets
└── .github/workflows/         ← db, anatomy, admin, edge, mobile, release
```

## Current status (2026-12-19)

| Milestone | State |
|---|---|
| M0 docs | ✅ full set indexed in `docs/README.md` |
| M1 foundation | ✅ Flutter app shell, auth, routing, data layer, design system |
| M2 anatomy | ✅ engine built & tested (56/56), synced into WebView, fallback atlas |
| M3 library | ✅ search/filter/favorites/detail with premium gating |
| M4 tutorials | ✅ bridge-driven animation + form/safety content |
| M5 workouts | ✅ plans, editor, live session, history, volume formula parity |
| M6 monetization | ✅ paywall + server-side entitlement chain (webhook tested) |
| M7 admin | ✅ Next.js console builds; RBAC 21/21; edge fns 15/15 |
| M8 production | ⏳ CI authored; store accounts & device QA pending (see `docs/QA_REPORT.md`) |

Executed test totals in-sandbox: **43 DB + 56 anatomy + 15 edge + 21 admin = 135 green**;
Flutter suites run in CI (SDK unavailable locally — honest detail in QA report).

## Product summary

| Capability | Free | Premium | Coach (future) |
|---|---|---|---|
| 3D anatomy explorer (muscle select, highlight, info) | ✅ full | ✅ full | ✅ |
| Exercise library | limited | full | full |
| 3D animated tutorials | selected | all + slow-motion | all |
| Workout plans | limited count | unlimited | unlimited + client plans |
| Workout tracking & history | basic | advanced analytics | client reports |
| Offline tutorial downloads | ❌ | ✅ | ✅ |

**Core workflows** (see `docs/PRD.md` §Acceptance): anatomy exploration → exercise tutorial → workout tracking → personalization → freemium upgrade → security isolation → cross-platform parity → production readiness.

## Technology stack

- **Mobile:** Flutter · Riverpod · GoRouter · Dio · Freezed · Drift (SQLite) · flutter_secure_storage
- **3D:** Three.js (TypeScript, WebGL2) · GLTF/GLB + Draco + KTX2 · Raycaster selection · AnimationMixer playback, embedded via a schema-validated JS bridge in a managed WebView
- **Backend:** Supabase (PostgreSQL + RLS, Auth, Storage, Edge Functions, Realtime)
- **Admin:** Next.js + React + TypeScript + Tailwind, Supabase Auth + RBAC
- **Subscriptions:** RevenueCat (Apple IAP + Google Play Billing), server-side entitlement validation
- **CI/CD:** GitHub Actions (format → analyze → test → security scan → build)

## Quick start

### Prerequisites
- Flutter 3.24+ (stable), Dart 3.5+
- Node.js 20+
- A Supabase project (CLI or hosted)

### Backend
```bash
cd supabase
supabase start                 # local stack
supabase db reset              # apply migrations + seed
supabase functions serve       # edge functions (subscriptions webhook, etc.)
```

### Mobile app
```bash
cd mobile
flutter pub get
flutter run --dart-define-from-file=env/dev.json
```

### 3D module (development)
```bash
cd anatomy-3d
npm install
npm run dev        # vite dev server
npm test           # vitest unit tests
npm run build      # production bundle served by the app's local asset server
```

### Admin dashboard
```bash
cd admin
npm install
npm run dev        # http://localhost:3000
npm run test       # unit tests
npm run build      # production build
```

## Security notes

- No service-role keys, payment secrets, or admin credentials ship in the mobile app, WebView bundle, or client JS — see `docs/SECURITY_POLICY.md`.
- All user-owned tables enforce **PostgreSQL Row Level Security**; subscription and admin tables are service-role-only.
- The Flutter ↔ Three.js bridge is an allow-listed, size-limited, schema-validated message channel (see `docs/THREE_JS_ARCHITECTURE.md` §Bridge).

## Documentation index

Start with [`docs/ARCHITECTURE.md`](docs/ARCHITECTURE.md) for the system design, [`docs/ROADMAP.md`](docs/ROADMAP.md) for the milestone plan, and [`docs/QA_REPORT.md`](docs/QA_REPORT.md) for executed verification results.
