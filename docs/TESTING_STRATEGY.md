# Testing Strategy

## Pyramid

```
        E2E (P1: integration_test + Supabase local)          ← thin
      /    Widget tests (Flutter) + page tests (Next)       ← medium
    /     Unit: DTOs, bridge codec, RBAC, webhook, RPC      ← thick (automated here)
  /       Static: tsc, flutter analyze, next build
```

## What runs where

| Suite | Command | Runner | Status |
|---|---|---|---|
| DB schema/seed/RLS/RPC (T1–T4) | `cd tools/db-tests && npm test` | PGlite in-process Postgres | ✅ **43/43 executed** |
| anatomy-3d engine | `cd anatomy-3d && npm test` | vitest | ✅ **56/56 executed** |
| anatomy type-check | `npx tsc --noEmit` | tsc | ✅ executed, clean |
| Edge logic | `cd tools/edge-tests && npm test` | vitest | ✅ **15/15 executed** |
| Admin RBAC/validation | `cd admin && npm test` | vitest | ✅ **21/21 executed** |
| Admin build | `cd admin && npm run build` | next build (type-check) | ✅ executed |
| Flutter unit/widget | `cd mobile && flutter test` | flutter_test | ⏳ authored, **not run in this sandbox** (no Flutter SDK — see QA_REPORT) |
| Flutter analyze | `flutter analyze` | analyzer | ⏳ authored for CI (`.github/workflows/mobile.yml`) |
| E2E (MVP+) | supabase local + `integration_test` | P1 | not yet |

## Coverage map (requirements → tests)

| Requirement | Test |
|---|---|
| 35 tables + helpers exist | db-tests T1 |
| Seed counts (regions/groups/muscles/equipment/exercises) | db-tests T1 |
| RLS: owner-only, unauthorized denied, zero-policy tables | db-tests T3 (both sides) |
| `complete_session` authz, volume formula, idempotency | db-tests T4 |
| Bridge allow-lists, 8 KB cap, slugs, URL traversal | anatomy vitest + Flutter `bridge_codec_test.dart` |
| Stand-in ↔ seed mesh parity | anatomy `parity.test.ts` |
| Quality tiers, player states, category mapping | anatomy vitest |
| DTO round-trips, volume calculator, entitlement TTL | Flutter `models_test.dart` |
| Design tokens + WCAG AA contrast + widget states | Flutter `design_system_test.dart` |
| Login validation/error/guest flows | Flutter `auth_flow_test.dart` |
| Exercise filter semantics | Flutter `exercise_filter_test.dart` |
| Admin role matrix (viewer/ editor/owner/suspended) | admin `rbac.test.ts` |
| Admin input validation + redaction | admin `validation.test.ts` |
| Webhook normalization/auth/idempotency keys | edge `revenuecat.test.ts` |

## Writing new tests (rules)

1. **A test only counts once it has been executed** — report exact pass/fail
   counts in `docs/QA_REPORT.md`; never claim unrun tests as green.
2. DB behavior changes → extend `tools/db-tests` (never weaken an
   unauthorized case to make it pass).
3. Bridge changes → update BOTH protocol tests and `docs/API_REFERENCE.md`.
4. Widget tests must not hit the network (fakes implement `AuthGateway`).
5. CI enforces suites per path (`.github/workflows/*`).

## Known gaps (tracked, not hidden)

- Flutter suites executed only in GitHub Actions (sandbox lacks Flutter SDK).
- E2E against local Supabase: P1 — highest-value next investment.
- Performance/load tests: P2 (k6 scenario sketched in `PERFORMANCE.md`).
