# Product Requirements Document (PRD) — FlexAnatomy

| | |
|---|---|
| Version | 1.0 |
| Status | Approved (M0) |
| Owners | Product, Architecture, QA |
| Related | `SRS.md`, `ARCHITECTURE.md`, `ROADMAP.md` |

## 1. Problem & opportunity
Fitness apps present exercises as flat lists or videos; users cannot connect *anatomy* to *training*. Competitors either offer static muscle charts (no interactivity) or expensive coach marketplaces with weak self-serve tooling. FlexAnatomy's differentiator: a **rotatable, tappable 3D muscular anatomy model** wired directly to an exercise library, animated tutorials, and a workout tracker, monetized via freemium.

## 2. Personas
| Persona | Description | Success signal |
|---|---|---|
| **Ayesha, 26 — beginner at home** | Trains 3×/week with bands + bodyweight; unsure which exercises hit which muscle | Selects muscle → follows tutorial → completes first tracked week |
| **Bilal, 31 — intermediate gym-goer** | Tracks progressive overload; wants PRs and split templates | Creates Push/Pull/Legs plan; logs sessions offline; upgrades for analytics |
| **Sara, 34 — personal trainer** | Manages own training; future Coach-plan client management | Uses favorites + plans; later adopts Coach plan |

## 3. Goals (MVP)
1. Workflow A–F from final acceptance criteria fully functional on Android + iOS.
2. ≥ 60% of activated users complete Workout A (muscle → exercise) in session 1.
3. Freemium conversion surface visible but non-intrusive; 100% of entitlement decisions server-verified.
4. 0 critical/high findings open in threat-model review at M8.

## 4. Non-goals (MVP)
AI coaching, camera form analysis, wearables, nutrition, social/community, multilingual (v2+ per §25 of master spec).

## 5. Feature requirements (prioritized)
### P0 — must ship
- **Auth:** email/password, email verification, forgot/reset password, Google, Apple, guest mode, secure session, logout, account deletion, session-expiry handling. (MFA optional, off by default.)
- **Onboarding:** display name, DOB (optional), height, weight, experience, goal (muscle building / weight management / strength / general fitness / endurance / flexibility), equipment, frequency, duration, location (home/gym), limitations (optional) + consent/privacy disclosures. Sensitive fields optional.
- **3D anatomy explorer:** front/back/left/right views, rotate, pinch-zoom, camera reset, muscle tap → raycast → ID → highlight → name + description → related exercises (primary vs secondary), multi-select where useful, muscle search, smooth selection animation, WebGL2 fallback to non-3D atlas. Muscle list per `DATABASE_SCHEMA.md` §muscles (≥ 24 named muscles incl. pectoralis major/minor, 3 deltoid heads, biceps/triceps/brachialis/forearms, rectus abdominis/obliques/transverse, lats/traps/rhomboids/erector spinae, quads/hamstrings/glutes max+med/adductors/abductors/gastroc/soleus).
- **Exercise library:** full record fields (ID, name, description, primary/secondary muscles, equipment, difficulty, category, thumbnail, 3D animation asset, tutorial video, start position, steps, breathing, sets/reps/rest, common mistakes, safety, alternatives, tags, content version, publication status); filters (muscle, equipment, difficulty, category, available equipment, name); sorting (popularity, name, difficulty); search suggestions; favorites.
- **3D tutorials:** per-exercise skeletal animation (distinct clip per exercise), play/pause/replay, speed control incl. slow-motion (premium), camera angles + front/side switch, steps, breathing, posture guidance, mistakes, safety, sets/reps, alternatives; content professionally reviewed; no medical claims.
- **Workouts:** custom plan CRUD, add/remove/reorder exercises, sets/reps/weight/rest config, save/duplicate/delete templates, suggested plans (Push, Pull, Legs, Upper, Lower, Full body, Beginner, Strength, Hypertrophy — all customizable), session start/pause/resume/finish, history, rest timer, PR detection, previous-workout comparison, workout summary/calendar/weekly-monthly stats, volume = Σ(sets × reps × weight) over completed sets (bodyweight sets counted with weight 0 and excluded from tonnage), editable entries, offline record + sync with conflict resolution.
- **Dashboard:** welcome, goal, weekly activity, streak, totals, duration, muscles trained, frequency, PRs, recent + recommended workouts, charts (weekly frequency, monthly history, volume, exercise progression, muscle distribution, goal completion), optional body measurements. No pseudo-precision calorie estimates.
- **Favorites/personalization:** favorite exercises/plans, recently viewed, recently trained muscles, recommended exercises via **transparent rule-based** recommendations (equipment ∩ goal ∩ undertrained muscle), preferred equipment/duration.
- **Freemium:** three levels (Free / Premium / Coach-future) per entitlement matrix in README; RevenueCat monthly + annual; paywall, purchase, restore, renewal/cancel/expire/refund/billing-retry handling; status sync; server-side validation; promo offers when supported; clear renewal disclosure; sandbox testing both stores.
- **Notifications:** workout reminders, streak reminders, achievements, new exercises, subscription notices, activity reminders; per-category preferences; OS permission respect; frequency caps (≤ 1/day default).
- **Security:** full `SECURITY_POLICY.md` + `THREAT_MODEL.md` control set enforced from day 1.

### P1 — should ship
- Achievements (`achievements`/`user_achievements` tables wired), muscle training history (premium), offline tutorial downloads (premium), advanced camera controls (premium), search suggestions, streak notifications.

### P2 — later
Coach plan (trainer dashboard, client management, messaging, reports), anything in master-spec §25.

## 6. Content quality requirements
Every exercise tutorial reviewed by a qualified fitness professional (reviewer + date tracked in `content_versions`). Mandatory fields: start position, execution, breathing, ROM guidance, common errors, beginner modification, equipment alternatives, safety warning. Copy must not claim medical advice, injury prevention guarantees, or AI diagnosis.

## 7. Analytics events (PII-minimal)
`user_registered, onboarding_completed, anatomy_viewed, muscle_selected, exercise_viewed, tutorial_started, tutorial_completed, workout_started, workout_completed, workout_saved, subscription_viewed, subscription_purchased, subscription_cancelled` + retention/DAU/MAU/MRR/churn/crash-free dashboards. No health values or body metrics in analytics payloads.

## 8. Acceptance criteria
Workflows A–H (final acceptance criteria of the master specification) — mirrored in `TEST_PLAN.md` §E2E and tracked in `QA_REPORT.md`.

## 9. Assumptions (logged per instructions)
1. No live Apple/Google developer accounts exist in this workspace — store steps are prepared as configuration + checklists, executed at M8 with real credentials.
2. Blender-authored GLB assets cannot be generated in this environment; the asset pipeline, manifest schema, and a programmatically generated anatomical stand-in GLB (clearly marked as placeholder content, replaced by Blender output in production) are delivered. Production GLBs come from licensed/Blender sources per `ASSET_PIPELINE.md`.
3. Flutter toolchain is unavailable in this build sandbox; Dart code + tests are authored to run under CI (`flutter test`), and this is reported honestly in `QA_REPORT.md`.
4. RevenueCat requires real store products; purchase flows are integration-tested against mocked offerings locally and documented for sandbox verification.
- **A-015** — Freezed/Drift replaced by hand-written DTOs + sqflite for
  verifiability without codegen (ADR-0006); behaviorally equivalent, cache
  isolated for a future Drift migration.
