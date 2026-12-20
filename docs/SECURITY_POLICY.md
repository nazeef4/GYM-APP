# Security Policy

Threat model, controls, and verification for FlexAnatomy. Baseline: OWASP
MASVS L2 / ASVS 4.0 where applicable. Report vulnerabilities responsibly
(see §7).

## 1. Trust boundaries

```
[Mobile app] --TLS--> [Supabase: PostgREST/RPC/Auth/Edge] <--signed-- [RevenueCat]
     |                        | service role (server-only)
[WebView bundle] <--JSON-->    |
 (allow-listed bridge)     [Next.js admin] (service role, RBAC, audit)
```

- **Client is untrusted.** Every request is authorized by RLS or by an edge
  function performing its own identity checks.
- **Secrets** (service-role key, RevenueCat webhook secret, RevenueCat API
  key) exist only in: Supabase secrets, CI/CD secrets, server env. Never in
  the app bundle, WebView JS, or the admin browser bundle
  (`NEXT_PUBLIC_*` is anon-key only).

## 2. Controls implemented (verified)

| # | Control | Verification |
|---|---|---|
| S1 | RLS enabled on **all** user tables; zero client policies on `subscriptions`, `subscription_events`, `user_entitlements`, `admin_users`, `audit_logs` | db-tests T3 (unauthorized reads/inserts fail, authorized pass) |
| S2 | `profiles` scoped `id = auth.uid()` | db-tests: cross-user read/update blocked |
| S3 | `exercises` client access is SELECT-only; UPDATE/DELETE → 0 rows / 42501 | db-tests |
| S4 | `is_admin()` is SECURITY DEFINER, validates `status='active'`, no client can grant itself admin | db-tests: non-admin elevation fails |
| S5 | Server-side entitlement writes only (edge fn + service role); client premium flag never trusted | code review + `users-delete`/webhook guards; status endpoint reads DB |
| S6 | Webhook authentication: shared-secret constant-time compare or HMAC-SHA256 over raw body | `tools/edge-tests` |
| S7 | Idempotent webhook (`subscription_events.event_id` PK) — replay is a no-op | edge-tests + db-tests schema |
| S8 | Account deletion: self-or-admin check before any write; PII scrub; sessions revoked | `users-delete` source |
| S9 | Admin API: `authorize()` per action, 401/403, audit row on denial; owner cannot self-suspend | admin vitest (21 tests) |
| S10 | Input validation on every admin mutation; unknown keys stripped (no mass assignment) | admin vitest `validation.test.ts` |
| S11 | WebView bridge: origin allow-list, command/event allow-list, 8 KB payload cap, slug + URL regex, `..` traversal rejected | anatomy vitest (56) + Flutter `bridge_codec_test.dart` |
| S12 | CSP on WebView bundle (`index.html`) and admin responses (incl. `frame-ancestors 'none'`) | configs |
| S13 | No `SELECT *` of secrets anywhere; audit metadata redaction helper | `redactSensitive` tests |
| S14 | Transport: HTTPS only (Supabase + CDN), HSTS at platform edge | deployment config |
| S15 | Secrets rotation: documented runbook | `docs/OPERATIONS_RUNBOOK.md` |

## 3. Mobile hardening

- Certificate pinning: deferred (assumption A-014: platform TLS + Supabase
  controls suffice for MVP; revisit at GA with pinning of `*.supabase.co`).
- Root/jailbreak detection: not enforced (usability trade-off, logged).
- Sensitive data at rest: session tokens via `flutter_secure_storage`
  (Keychain/Keystore); workout cache in plain SharedPreferences is non-PII.
- Screenshot blocking on paywall/account screens: P2.
- Deep links: validated host allow-list in `app_router.dart`.

## 4. Admin hardening

- Roles viewer < editor < owner, enforced **server-side** per route
  (`admin/src/lib/rbac.ts`), UI hiding is cosmetic only.
- Suspended admins: all actions denied (matrix test).
- Session: Supabase Auth cookies; MFA required for owners (enforced by auth
  config, not just UI copy).
- Every mutation writes `audit_logs` (actor, action, target, metadata, IP).

## 5. Dependency & supply chain

- Lockfiles committed for all four Node packages; CI uses `npm ci`.
- Dependabot: enable via GitHub UI (`.github/dependabot.yml` provided).
- Flutter/Gradle: `flutter pub get` from pub.dev only; no custom maven repos.

## 6. Data-in-transit & privacy

See `docs/DATA_PRIVACY.md` for retention, export, and deletion.

## 7. Reporting a vulnerability

1. Email security@flexanatomy.app (or open a private GitHub security advisory).
2. We acknowledge within 72 h; critical fixes target ≤ 7 days.
3. Do not file public issues for exploitable bugs.

## 8. Out of scope / known limitations (MVP)

- No client-side certificate pinning (A-014).
- No binary iOS/Android hardening (obfuscation) — P2.
- Rate limiting on PostgREST relies on Supabase platform defaults; analytics
  edge function adds explicit limiting before GA.
