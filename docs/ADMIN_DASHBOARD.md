# Admin Dashboard

Next.js 14 (App Router) console for content, users, and audit. Source:
`admin/`. **Status: builds clean (`next build` ✅) with 21/21 RBAC &
validation tests ✅.**

## Access & RBAC

- Sign-in: Supabase Auth email/password (MFA enforced for owners).
- Role resolved **server-side** from `admin_users` on every request
  (`getPrincipal()`); UI filtering is cosmetic — API calls re-check.
- Matrix (viewer ⊂ editor ⊂ owner) in `src/lib/rbac.ts`:

| Capability | viewer | editor | owner |
|---|---|---|---|
| View dashboard/users/exercises/muscles/audit/subs | ✓ | ✓ | ✓ |
| Edit exercises, publish, muscle mappings, media, tutorials | — | ✓ | ✓ |
| Suspend users, send announcements, manage roles | — | — | ✓ |

- Suspended admins: everything denied (tested).
- Self-suspend blocked (lockout protection).

## Screens

| Route | Purpose | Notes |
|---|---|---|
| `/login` | sign-in | error copy generic (no user enumeration) |
| `/dashboard` | live counts: users, 7d signups/workouts, published content, premium | service-role reads |
| `/users` | search, subscription status, suspend (owner) | audited |
| `/exercises` | list, publish toggle (editor+), version/status | select-only for viewers |
| `/exercises/[id]` | edit fields, muscle mapping, tutorial review panel | bumps `content_version` + `content_versions` row |
| `/muscles` | 26 muscles + mesh mappings; add mapping (editor+) | enforces mesh-name regex |
| `/audit` | filterable `audit_logs` (actor, action, target, metadata) | owner-visible history |

## API route handlers

| Endpoint | Auth | Validation |
|---|---|---|
| `PATCH /api/exercises/:id` | publish/edit/view actions | `validateExercisePatch` (enums, lengths, strip unknown keys) |
| `POST /api/users/:id/suspend` | `users.suspend` (owner) | no self-suspend; audit on allow+deny |
| `POST /api/muscles/mesh` | `muscles.edit` | `validateMeshMapping` (slug/regex), muscle existence |

All handlers: `AuthzError` → 401/403 + `audit_logs` row; secrets never
accepted from the client (`redactSensitive` before logging metadata).

## Security posture

- `SUPABASE_SERVICE_ROLE_KEY` server-only (no `NEXT_PUBLIC_` prefix) — see
  `.env.example`.
- CSP + `frame-ancestors 'none'` + nosniff headers (next.config.mjs).
- Audit trail: every mutation and denial logged (`audit()` helper).
- Dependencies locked; CI: `admin` workflow (tests + production build).

## Local development

```bash
cd admin
cp .env.example .env.local   # fill from Supabase dashboard
npm ci
npm run dev                  # http://localhost:3000
npm test                     # RBAC + validation (21)
npm run build                # type-checked production build
```

Seed an admin: `insert into admin_users (user_id, role, status) values
(auth_uid(), 'owner', 'active')` as service role (or SQL editor).

## Roadmap

- P1: exercise creation form (`/exercises/new`), image upload (signed URLs),
  announcement composer, MFA enforcement UI.
- P1: role management screen (owner) with `roles.manage`.
- P2: analytics SQL views, bulk CSV import for exercises.
