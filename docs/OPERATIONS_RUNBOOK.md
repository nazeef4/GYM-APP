# Operations Runbook

Day-2 procedures for operating FlexAnatomy. Escalation: on-call rotation
(owner for MVP).

## Health checks

| Signal | Where | Healthy |
|---|---|---|
| API latency | Supabase dashboard | p95 < 300 ms |
| Webhook success rate | RevenueCat → logs | > 99% |
| Edge function errors | `supabase functions logs` | 0 sustained |
| CI | GitHub Actions | green on main |
| Crash rate | analytics (post-GA) | < 0.5% sessions |

## Common incidents

### 1. Webhook not updating entitlements
1. `supabase functions logs revenuecat-webhook` — look for 401 (secret
   mismatch) or 500 (DB).
2. Verify secret: `supabase secrets list` → `REVENUECAT_WEBHOOK_AUTHORIZATION`
   matches the RevenueCat webhook header.
3. Check `subscription_events` for duplicates/processing lag.
4. Replay from RevenueCat dashboard (safe — idempotent).

### 2. Stale premium in app
- Client cache TTL ≤ 24 h; force refresh: kill app / Profile → subscription
  row refresh. Verify row in `user_entitlements` (service role query).

### 3. Bad exercise content shipped
1. Admin → Exercises → set status `draft` (audit logged).
2. Clients: soft-deleted/draft invisible immediately (no deploy needed).
3. Fix → new `content_versions` row with reviewer.

### 4. 3D model broken after asset update
1. Run `tools/sync-web.sh`, commit synced assets (CI enforces sync).
2. Mesh names must match seed (`docs/ANATOMY_3D.md §Authoring`); parity test
   fails if body/seed drift.
3. Emergency: bridge emits `fallback` → Flutter atlas shows (graceful).

### 5. Rotation of secrets
| Secret | Rotate | Then |
|---|---|---|
| `SUPABASE_SERVICE_ROLE_KEY` | Supabase dashboard → API keys | redeploy admin + edge (env) |
| `REVENUECAT_WEBHOOK_AUTHORIZATION` | RC dashboard + `supabase secrets set` | update RC webhook header |
| Supabase anon key | rotates with project | ship app update if changed |
| Admin passwords | Supabase auth | immediate |

### 6. Database migration failure
- Migrations are forward-only with tests in `tools/db-tests`. Rollback =
  restore from PITR backup (Supabase) + fix-forward migration.
- Never edit an applied migration; add `000N_*.sql`.

### 7. Support macros (copy-paste)

**Refund:** "Refunds are handled by the App Store / Google Play —
Subscription settings → your FlexAnatomy subscription → Request refund. We
can't issue refunds directly, but I've confirmed your access is active."

**Delete account:** "Profile → Delete account performs deletion immediately
(favorites and measurements erased, plans removed, PII anonymized). This can't
be undone. Want me to wait while you do it?"

**Cancel:** "Cancel anytime: App Store subscription settings (or Google Play
→ Payments & subscriptions) → FlexAnatomy → Cancel. You keep premium until the
period ends."

**Restore:** "Profile → Subscription → Restore purchases (same Apple/Google
account used at purchase)."

## Backup & DR

- Supabase PITR: 7 days (plan: 30 days at GA).
- Seed is reproducible (`supabase/seed.sql`); user data restore = PITR.
- RPO ≤ 24 h (managed WAL), RTO ≤ 4 h (restore + migrate).

## On-call checklist (weekly)

1. CI green; 2. webhook errors; 3. new abuse reports; 4. content review queue
(`content_versions` pending); 5. dependency PRs (Dependabot).
