# System Architecture — FlexAnatomy

Status: **Approved for Milestone 1** · ADRs live in `docs/adr/`.

---

## 1. High-level system diagram

```mermaid
flowchart TB
    subgraph Client["Client tier"]
        F["Flutter app<br/>(Android · iOS)"]
        WV["Managed WebView<br/>Three.js anatomy / tutorial renderer"]
        F <-->|"JS Bridge<br/>(validated messages)"| WV
    end

    subgraph AdminTier["Admin tier"]
        N["Next.js admin dashboard<br/>(RBAC, MFA)"]
    end

    subgraph BaaS["Supabase (BaaS)"]
        AUTH["Supabase Auth<br/>(JWT issuer)"]
        PGRS["PostgreSQL + RLS<br/>(35 tables)"]
        REST["PostgREST / Data API"]
        EF["Edge Functions<br/>· validate-purchase<br/>· entitlement-sync<br/>· revenuecat-webhook<br/>· admin-api"]
        STO["Storage<br/>(thumbnails, tutorials)"]
        RT["Realtime (optional)"]
    end

    subgraph External["Third-party services"]
        RC["RevenueCat<br/>→ Apple IAP / Play Billing"]
        CDN["Cloudflare R2 + CDN<br/>(GLB, video)"]
        MUX["Mux / Cloudflare Stream"]
        FB["Firebase Crashlytics + FCM"]
        SN["Sentry"]
        PH["PostHog"]
    end

    F -->|"REST /v1 (JWT)"| REST
    F --> AUTH
    F -.->|"signed URLs"| CDN
    F -.->|"push"| FB
    N --> REST
    N --> AUTH
    EF --> PGRS
    EF --> RC
    RC -->|"webhook (signed)"| EF
    WV -.->|"fetch GLB"| CDN
```

**Key rule:** the mobile app talks only to PostgREST (RLS-scoped), Supabase Auth, Edge Functions, and signed CDN URLs. The `service_role` key exists exclusively on Edge Functions/server side. The WebView bundle contains **zero** secrets.

---

## 2. Logical layers (mobile)

```mermaid
flowchart TB
    UI["UI layer — Flutter widgets / screens (presentation)"]
    RIV["Riverpod providers — controllers, notifiers (state)"]
    DOM["Domain layer — entities, repository interfaces, use-cases"]
    DATA["Data layer — DTOs (Freezed+json_serializable), remote/local data sources"]
    SEC["Secure storage — Keychain / Keystore"]
    DB["Drift/SQLite cache — offline reading + workout recording"]
    NET["Dio client — interceptors: auth refresh, retry, logging (release: redacted)"]

    UI --> RIV --> DOM --> DATA
    DATA --> NET
    DATA --> DB
    DATA --> SEC
```

- **Unidirectional data flow.** Screens never call Dio directly; they watch providers.
- **Repository pattern** isolates the UI from whether data came from network, cache, or offline queue.
- **Offline-first writes:** workout sets recorded offline go into Drift and are synced by a background queue with version-based conflict resolution (last-writer-wins on `updated_at` + user-visible merge for workout sets).

---

## 3. 3D subsystem separation

| Concern | Owner |
|---|---|
| Rendering, raycasting, animation playback, camera | `anatomy-3d/` (Three.js, TypeScript) |
| Muscle ↔ mesh identification | `muscle_mesh_mappings` table → exported JSON manifest consumed by 3D layer |
| Business rules (premium gating, fetching exercises) | Flutter (never in JS) |
| Secrets | **nowhere in the WebView** |

Communication is a **strict bridge** (see `docs/THREE_JS_ARCHITECTURE.md`):
- Flutter → JS: `selectMuscle`, `setView`, `playExercise`, `pause`, `setSpeed`, `resetCamera`, `setQuality`
- JS → Flutter: `muscleSelected {muscleId, meshId}`, `cameraChanged`, `animationState`, `bridgeReady`, `error {code}`
- Every message: JSON schema validated, type allow-listed, payload ≤ 8 KB, no `eval`, no arbitrary navigation, local `file://`/app-asset origin only.

---

## 4. Backend architecture

**Modular monolith on Supabase** (deliberately not microservices — ADR-0003):

1. **PostgreSQL** — system of record. Normalized schema, FK integrity, RLS on every user table. Documented in `DATABASE_SCHEMA.md`.
2. **PostgREST** — auto-generated, versioned REST read/write surface, constrained by RLS + views + RPCs.
3. **Edge Functions (Deno)** — the *only* place service-role logic lives:
   - `revenuecat-webhook` — signature verification, idempotent event processing (event_id), writes `subscription_events` + `user_entitlements`.
   - `entitlements-sync` — server-side purchase validation, reconciliation.
   - `admin-api` — RBAC-checked administrative mutations + audit logging.
   - `notifications-dispatch` — FCM fan-out for scheduled reminders.
4. **Future:** NestJS service is introduced only when a concrete need (heavy background jobs, multi-tenant coach marketplace) appears — ADR-0004.

### Entitlement trust model
```
Purchase → RevenueCat → signed webhook → Edge Function (verify signature, replay-protect)
        → subscription_events (idempotent) → user_entitlements (source of truth)
Mobile: GET /v1/subscriptions/status → served from user_entitlements (RLS), never a client flag
```
Client-side premium booleans are **cache hints only** with a TTL ≤ 24 h, always reconciled server-side.

---

## 5. Environment & configuration

| Env | Flutter define file | Supabase | Assets |
|---|---|---|---|
| dev | `env/dev.json` | local CLI stack | local / dev CDN |
| staging | `env/staging.json` | staging project | staging bucket |
| prod | `env/prod.json` (CI secret) | prod project | R2 + Cloudflare CDN |

`--dart-define-from-file` supplies `SUPABASE_URL`, `SUPABASE_ANON_KEY`, `REVENUECAT_API_KEY` (Android/iOS), `ENV_NAME`. The anon key is publishable by design; anything privileged is server-side only. CI runs gitleaks + npm audit + `dart pub audit` equivalents.

---

## 6. Project folder structure

```
mobile/
├── lib/
│   ├── main.dart
│   ├── app/                    # app bootstrap, router, theme
│   │   ├── router/
│   │   └── theme/              # design tokens, dark/light schemes
│   ├── core/                   # errors, result types, constants, utils
│   ├── design/                 # design system components (buttons, cards, …)
│   ├── features/
│   │   ├── auth/               # login/register/reset/otp + providers
│   │   ├── onboarding/
│   │   ├── anatomy/            # explorer screen, bridge wrapper, muscle sheet
│   │   ├── exercises/          # library, filters, detail, favorites
│   │   ├── tutorials/          # 3D tutorial screen + controls
│   │   ├── workouts/           # plans, session runner, rest timer, history
│   │   ├── dashboard/          # analytics, charts, measurements
│   │   ├── subscriptions/      # paywall, offerings, status
│   │   ├── profile/            # settings, notification prefs, account deletion
│   │   └── admin_bridge/       # deep-link handoff to admin web only
│   ├── data/
│   │   ├── dto/                # freezed models
│   │   ├── remote/             # Dio api clients per module
│   │   ├── local/              # Drift tables + DAOs
│   │   └── repositories/
│   └── shared/                 # widgets shared across features
├── test/                       # unit + widget tests
└── integration_test/           # driver tests (workflow A–G)
```

anatomy-3d/ → src/{core,bridge,scenes,assets,quality} · admin/ → src/{app,features,lib} · supabase/ → migrations, functions, seed.sql

---

## 7. Cross-cutting concerns

- **Observability:** Crashlytics + Sentry (errors), PostHog (product events, PII-scrubbed), custom uptime probe on `/v1/health`.
- **Performance budget:** 60 fps target, TTI < 3 s on mid-range Android, GLB ≤ 6 MB/asset with Draco+KTX2, progressive loading, low/high quality tiers, non-3D fallback (static 2D atlas + muscle list) when WebGL2 unavailable.
- **Accessibility:** WCAG AA contrast in both themes, Semantics labels on all interactive 3D overlays, haptics only on intentional confirmations.
- **Release:** signed AAB + IPA, Play/App Store review checklists in `DEPLOYMENT_GUIDE.md`.

---

## 8. Architecture Decision Records

| ADR | Decision |
|---|---|
| [ADR-0001](adr/ADR-0001-riverpod-gorouter.md) | Riverpod + GoRouter as state/navigation standard |
| [ADR-0002](adr/ADR-0002-webview-threejs.md) | Three.js in managed WebView over Flutter GL views |
| [ADR-0003](adr/ADR-0003-modular-monolith.md) | Supabase modular monolith, no premature microservices |
| [ADR-0004](adr/ADR-0004-entitlements-server-side.md) | Server-side entitlement source of truth |
| [ADR-0005](adr/ADR-0005-offline-sync-strategy.md) | Drift queue + versioned last-writer-wins sync |
