# Release Management

## Versioning

- App: semver `MAJOR.MINOR.PATCH` in `mobile/pubspec.yaml` (`version: 1.0.0+1`
  — build number increments every store build).
- Content: `exercises.content_version` (semver, bumped by admin edits —
  `content_versions` rows record reviewer + summary).
- Bridge protocol: `docs/API_REFERENCE.md` header (`v1.0`); breaking changes
  require coordinated engine+app release.
- Admin dashboard: package version, deployed independently.

## Branching & flow

```
feature/* → PR → main (CI green required) → release/vX.Y.Z tag → store track
```

- `main` is always releasable: db-tests, anatomy, admin, edge, mobile
  workflows must pass (branch protection recommended).
- Hotfix: `hotfix/*` from tag, cherry-picked back to main.

## Pre-release checklist (`.github/workflows/release.yml` runs the automated part)

1. [ ] All CI workflows green on the release commit
2. [ ] `docs/QA_REPORT.md` updated with current results
3. [ ] Content review sign-off for any new exercises (`content_versions`)
4. [ ] Privacy label + store listing metadata reviewed
5. [ ] RevenueCat sandbox purchase tested on both platforms
6. [ ] Migration applied to **staging**, then production (never skip staging)
7. [ ] Edge functions deployed: `supabase functions deploy revenuecat-webhook users-delete`
8. [ ] Secrets present in prod (`REVENUECAT_WEBHOOK_AUTHORIZATION`)
9. [ ] `tools/sync-web.sh` run — WebView bundle committed in sync
10. [ ] Tag `vX.Y.Z` pushed; release notes drafted from PR list

## Store submission

| Step | iOS | Android |
|---|---|---|
| Build | `flutter build ipa --release` (CI: fastlane lane, P1) | `flutter build appbundle --release` |
| Review | TestFlight internal → App Review | Internal testing → production |
| Phased release | 7-day phased rollout on | Staged rollout 10% → 100% |
| Rollback | Previous build promoted; RC entitlements unaffected | Same |

Store-specific metadata lives in `fastlane/` (P1 scaffold) — screenshots and
copy are release-owned, not code-owned.

## Deprecation

- API/bridge commands: 2 minor versions of dual support, then removal noted
  in `docs/API_REFERENCE.md` changelog.
- DB columns: expand → migrate → contract (never in one release).

## Post-release verification (within 24 h)

- Crash-free sessions ≥ 99.5% (analytics)
- Webhook deliveries succeeding (RevenueCat dashboard)
- Admin overview numbers look sane (users, sessions)
- Spot-check: fresh install → register → onboarding → browse anatomy →
  start a workout → finish (smoke script §9 QA)
