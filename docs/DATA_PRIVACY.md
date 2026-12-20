# Data Privacy & GDPR/CCPA Compliance

## Data inventory

| Data | Where | Purpose | Retention |
|---|---|---|---|
| Email, display name, avatar | `profiles` | account, auth | until deletion + 30 d backup window |
| Password | Supabase Auth (bcrypt) | auth | until account deletion |
| Body measurements, weight/height prefs | `user_measurements`, `user_preferences` | fitness features | until deletion |
| Workout plans/sets/sessions | `workout_plans*`, `workout_sessions*` | core feature | until deletion (soft) |
| Equipment, goals, limitations | `user_preferences` | onboarding/personalization | until deletion |
| Favorites | `user_favorites` | feature | hard-deleted on account delete |
| Device push tokens | `push_subscriptions` | notifications | hard-deleted on account delete |
| Subscription receipts | RevenueCat + `subscriptions` (no card data) | billing | per store policy (7 yrs for tax) |
| Webhook payloads | `subscription_events.raw_event` | idempotency/audit | 12 months (prune job, P1) |
| Analytics events | planned `analytics_events` | product analytics | 13 months, no PII |
| Admin actions | `audit_logs` | security | 24 months |

**Never collected:** precise location, contacts, health records, photos
(optional avatar URL only), advertising IDs.

## User rights workflow

| Right | Implementation |
|---|---|
| Access (Art. 15) | `profile_repository.exportUserData()` assembles profile, preferences, measurements, plans, favorites, onboarding into JSON from owner-scoped endpoints (UI button: P1) |
| Rectification | Profile edit + measurement sheet |
| Erasure (Art. 17) | **Profile → Delete account** → `users-delete` edge function: PII scrub (`display_name='Deleted user'`, email → `deleted+<uuid>@example.invalid`), favorites/measurements/preferences hard-deleted, plans soft-deleted, sessions revoked. Historical aggregates retained without identifiers |
| Portability | JSON export as above |
| Objection / opt-out | Analytics toggle in Profile; notification prefs per channel |

## Children

App is rated 13+; no knowing collection from under-13s (store listing
attestation). If discovered → immediate purge.

## Processors & transfers

- **Supabase** (DB, auth, edge) — subprocessors listed in store privacy label.
- **RevenueCat** (billing) — receives user id (our UUID) + purchase state.
- **Apple/Google** — purchase processing under their terms.
- No third-party advertising or tracking SDKs.

## Deletion edge case: RevenueCat

After account deletion the RevenueCat app_user_id (our UUID) should be
converted to an anonymous id to stop event delivery — **follow-up GA task**
(webhook on `user.delete` or scheduled function). Until then, events for
deleted UUIDs are ignored by the status endpoint (profile check).

## Breach response

1. Contain (rotate `SUPABASE_SERVICE_ROLE_KEY`, `REVENUECAT_WEBHOOK_AUTHORIZATION`).
2. Assess scope from `audit_logs` + query logs.
3. Notify authority ≤ 72 h (GDPR Art. 33) and users if high risk (Art. 34).
4. Postmortem into `docs/OPERATIONS_RUNBOOK.md`.

## Store privacy labels (input for listing)

Data types: Email Address (Account Info), Name (Account Info), Product
Interaction (Usage Data — analytics, optional), Purchase History
(Billing). Linked to user, not used for tracking/advertising.
