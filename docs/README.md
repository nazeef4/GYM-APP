# FlexAnatomy Documentation Index

20 documents (master prompt §26) + this index. Read order for new
contributors: README → ARCHITECTURE → ROADMAP → TESTING_STRATEGY.

| # | Document | Contents |
|---|---|---|
| 1 | `../README.md` | Repo overview, quickstart, entitlement matrix |
| 2 | `ARCHITECTURE.md` | System diagram, layers, bridge design, folder structure, ADR index |
| 3 | `ROADMAP.md` | M0–M8 milestones with exit gates |
| 4 | `PRD.md` | Personas, features P0–P2, logged assumptions |
| 5 | `DATABASE_ERD.md` | ERD, table groups, relationships (migration is authoritative) |
| 6 | `UI_UX_GUIDELINES.md` | Principles, flows, screens |
| 7 | `DESIGN_SYSTEM.md` | Tokens, components, states, motion |
| 8 | `API_REFERENCE.md` | REST/RPC/edge/bridge contracts |
| 9 | `SECURITY_POLICY.md` | Threat model, OWASP controls, verification table |
| 10 | `DATA_PRIVACY.md` | GDPR inventory, rights, retention, breach response |
| 11 | `MONETIZATION.md` | RevenueCat tiers, flow, paywall rules, metrics |
| 12 | `RELEASE_MANAGEMENT.md` | Versioning, checklist, store submission |
| 13 | `OPERATIONS_RUNBOOK.md` | Incidents, rotation, support macros, DR |
| 14 | `TESTING_STRATEGY.md` | Pyramid, coverage map, executed results |
| 15 | `PERFORMANCE.md` | Budgets, quality tiers, load scenario |
| 16 | `ACCESSIBILITY.md` | WCAG AA targets, audits, checklist |
| 17 | `ANATOMY_3D.md` | Engine, bridge, asset authoring rules |
| 18 | `CONTENT_PIPELINE.md` | Exercise review workflow, editorial rules |
| 19 | `NOTIFICATIONS.md` | Channels, preferences, scheduling |
| 20 | `ANALYTICS.md` | Event allow-list, transport, privacy |
| — | `ADMIN_DASHBOARD.md` | Next.js console: RBAC, routes, API |
| — | `QA_REPORT.md` | Executed test results & honest gaps |
| — | `CONTRIBUTING.md` | Dev setup, PR rules, commit conventions |

Machine-readable contracts live in code (`supabase/migrations`, `anatomy-3d/src/bridge`,
`admin/src/lib`) — this folder narrates them; when they diverge, **code wins
and this folder must be updated in the same PR**.
