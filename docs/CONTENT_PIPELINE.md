# Exercise Content Pipeline

Professional content lifecycle — no medical claims, review before publish
(master-prompt requirement).

## Entities

```
exercise (draft) ──▶ content_versions (v1.0.0, reviewer, summary)
   │                     ▲ bump on every admin content edit
   ├─ exercise_steps (ordered instructions)
   ├─ exercise_tutorials (form/safety text, review_status, reviewed_by)
   ├─ tutorial_videos (licensed sources, aspect, required flag)
   ├─ exercise_muscles (role: primary|secondary|synergist, side)
   └─ exercise_equipment (required|optional|substitutes)
```

## Workflow

1. **Draft** — editor creates exercise in admin (status `draft`). Clients
   never see drafts (RLS + admin-only write).
2. **Review** — qualified reviewer (CSCS/physio or equivalent) checks
   technique text, safety notes, contraindications; sets
   `review_status='approved'` + `reviewed_by` + `content_versions` row.
3. **Publish** — owner/editor flips `status=published` (audited).
4. **Revise** — edit bumps `content_version` minor; re-review required when
   `review_status` returns to `pending`.
5. **Archive** — `archived` hides from clients but keeps history.

## Editorial rules

- **No medical claims**: text may describe *exercise technique*, never
  diagnose/treat disease, never promise outcomes ("rehab", "cure", "fixes
  back pain" forbidden). Safety notes must exist for every published
  exercise.
- Instructions: second person, ≤ 20 words per step, 4–8 steps.
- Equipment names come from the `equipment` table (no free text).
- Muscle links must reference seed slugs (26) — invalid slugs rejected.
- Videos: licensed/CC0 or self-produced; store attribution in
  `tutorial_videos.source_url`.
- Pronoun-neutral language; avoid gendered assumptions.

## QA checklist per exercise (reviewer)

- [ ] Starting position described safely
- [ ] Breathing guidance present
- [ ] Common mistakes ≥ 2
- [ ] Safety notes mention stop-conditions (pain, dizziness)
- [ ] Beginner modification for advanced moves
- [ ] No medical/therapeutic claims (grep-level: none of: cure, treat,
      rehab, heal, prescription)
- [ ] 3D animation category mapped (`categoryForExercise`)
- [ ] Muscles match the movement (primary ≤ 3)

## Tooling

- Admin exercises list shows status/version (publish toggle audited).
- `content_versions` query = change log (reviewer attribution).
- CI: seed count check (36 published) in db-tests keeps fixtures aligned.
