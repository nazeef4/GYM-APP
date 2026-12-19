# Monetization: RevenueCat Freemium

## Tiers

| | Free | Premium |
|---|---|---|
| 3D anatomy explorer | ✓ | ✓ |
| Exercise library (36+ exercises) | ✓ | ✓ |
| Workout plans & history | ✓ (3 active plans) | ✓ unlimited |
| Animated tutorials | ✓ (1 per exercise) | ✓ all + slow-mo |
| Advanced analytics | — | ✓ |
| Custom templates | — | ✓ |
| Priority support | — | ✓ |

Gating is enforced **server-side**: `user_entitlements` rows decide access at
the API/RPC layer; the client renders from `GET /v1/subscriptions/status`.

## Products (RevenueCat dashboard config)

| Product ID | Platform | Period | Intro |
|---|---|---|---|
| `premium_monthly` | iOS + Android | 1 month | 7-day free trial |
| `premium_yearly` | iOS + Android | 1 year | 7-day free trial |

Entitlement id: **`premium`** (granted by both products). Offerings:
`default` with packages `monthly` / `yearly`.

## Event flow (authoritative)

```
Store purchase → RevenueCat → signed webhook → supabase/functions/revenuecat-webhook
  ├─ insert subscription_events (event_id PK = idempotency)
  └─ upsert user_entitlements (active, expires_at)
App ── GET /v1/subscriptions/status ── reads user_entitlements (TTL ≤24h cache)
```

- Client never parses store receipts directly (RC SDK does) and never sets
  entitlement flags.
- Webhook secret: `supabase secrets set REVENUECAT_WEBHOOK_AUTHORIZATION=...`
  — never committed (see `supabase/functions/.env.example`).

## Paywall UX rules

- Shown from: onboarding skip-to-premium, tutorial slow-mo gate, 4th plan
  creation, dashboard analytics card, `/paywall?reason=<source>` deep links.
- Always displays: product name, price (from RC offerings — no hardcoded
  prices), trial terms, **renewal disclosure** ("subscription renews unless
  cancelled at least 24 h before the period ends"), links to privacy policy
  and terms.
- Restore purchases button on every paywall (store requirement).
- No fake urgency, no pre-checked boxes, cancel instructions in-app.

## Refunds & upgrades

Handled by store policies; support playbook:
`docs/OPERATIONS_RUNBOOK.md §Support macros`.

## Testing without store accounts (assumption A-003)

- Local: `MockEntitlements` path in `subscription_repository` flips
  `premium` from a dev settings toggle; webhook handler is covered by
  `tools/edge-tests` with synthetic events.
- Testers use StoreKit/Play license testers before GA.

## Metrics (weekly review)

Trial starts → trial→paid conversion (target ≥ 40%) → churn (target < 6%
monthly) → revenue per active user. Source: RevenueCat charts + `subscriptions`
table aggregates (server-side SQL view, P2).
