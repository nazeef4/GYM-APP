# Contributing

## Repos & stacks

| Path | Stack | Gate |
|---|---|---|
| `mobile/` | Flutter (Riverpod, GoRouter, Drift-ready, Freezed-ready) | `flutter analyze` + `flutter test` |
| `anatomy-3d/` | Vite + TypeScript + Three.js | `tsc --noEmit` + `vitest` + `build` |
| `supabase/` | SQL migrations, seed, Deno edge functions | `tools/db-tests` + `tools/edge-tests` |
| `admin/` | Next.js 14 + Tailwind | `vitest` + `next build` |
| `docs/` | Markdown | reviewed with the code they describe |

## Local setup

```bash
# DB contract tests (no server needed — PGlite)
cd tools/db-tests && npm ci && npm test          # expect 43

# 3D engine
cd anatomy-3d && npm ci && npm test && npm run build
bash ../tools/sync-web.sh                          # refresh mobile assets

# Edge logic
cd tools/edge-tests && npm ci && npm test          # expect 15

# Admin
cd admin && npm ci && npm test && npm run build    # expect 21 + clean build

# Mobile (requires Flutter SDK ≥ 3.27)
cd mobile && flutter pub get && flutter analyze && flutter test
```

## PR rules

1. **Green required:** every suite touched by your diff must pass locally;
   state exact counts in the PR description. Never claim an unrun test.
2. Bridge changes: update `anatomy-3d` tests **and** Dart codec test
   **and** `docs/API_REFERENCE.md` in the same PR.
3. DB changes: additive migrations only (`000N_*.sql`), extend
   `tools/db-tests` with authorized + unauthorized cases for new tables.
4. `anatomy-3d` changes → run `tools/sync-web.sh` and commit the asset diff
   (CI fails on stale assets).
5. Content: follow `docs/CONTENT_PIPELINE.md` (review before publish, no
   medical claims).
6. Secrets never enter the repo (see `docs/SECURITY_POLICY.md` §2). Use
   `.env.example` files.

## Commits

Conventional-ish: `feat(mobile): …`, `fix(anatomy): …`, `docs(security): …`,
`test(db): …`. One concern per PR.

## Review checklist

- [ ] Tests executed (counts pasted), not just written
- [ ] Docs updated where behavior changed
- [ ] No secrets / PII in diff
- [ ] New user-data paths have RLS + tests
- [ ] Accessibility impact considered (states, labels, targets)
