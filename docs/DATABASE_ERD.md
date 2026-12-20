# Database ERD — FlexAnatomy (PostgreSQL / Supabase

```mermaid
erDiagram
    profiles ||--o| user_preferences : has
    profiles ||--o{ user_goals : has
    profiles ||--o{ user_measurements : records
    profiles ||--o{ user_progress : tracks
    profiles ||--o{ user_favorites : favorites
    profiles ||--o{ workout_plans : owns
    profiles ||--o{ workout_sessions : performs
    profiles ||--|| subscriptions : holds
    profiles ||--o{ notifications : receives
    profiles ||--o{ exercise_feedback : gives
    profiles ||--o{ user_achievements : earns

    body_regions ||--o{ muscle_groups : contains
    muscle_groups ||--o{ muscles : contains
    muscles ||--o{ muscle_mesh_mappings : maps_to_3d
    muscles ||--o{ exercise_muscles : targeted_by
    exercises ||--o{ exercise_muscles : targets
    exercises ||--o{ exercise_equipment : requires
    equipment ||--o{ exercise_equipment : used_in
    exercises ||--o{ exercise_media : has_media
    exercises ||--o{ exercise_animations : has_animation
    exercises ||--o{ exercise_tutorials : has_tutorial
    exercises ||--o{ exercise_steps : has_steps
    exercises ||--o{ exercise_feedback : receives
    exercises ||--o{ content_versions : versioned_by
    exercises }o--|| content_versions : current_version
    exercise_tutorials ||--o{ exercise_steps : contains

    workout_plans ||--o{ workout_plan_exercises : contains
    exercises ||--o{ workout_plan_exercises : referenced_by
    workout_plans ||--o{ content_versions : versioned_by

    workout_sessions ||--o{ workout_session_exercises : contains
    workout_plans ||--o{ workout_sessions : generated_from
    exercises ||--o{ workout_session_exercises : performed
    workout_session_exercises ||--o{ workout_sets : has_sets
    workout_sessions ||--o{ workout_history : archived_to

    subscriptions ||--o{ subscription_events : emits
    subscriptions ||--o{ user_entitlements : grants
    user_entitlements }o--|| profiles : belongs_to

    profiles ||--o{ audit_logs : actions_logged
    admin_users ||--o{ audit_logs : performs
    achievements ||--o{ user_achievements : earned_by
    profiles ||--o{ notification_preferences : configures
```

## Relationship notes
- `exercise_muscles` carries `role` (`primary` | `secondary`) + `side` (`both` | `left` | `right`) — exercises target multiple muscles anatomically.
- `muscle_mesh_mappings` maps `muscles.id` → `mesh_name`/`mesh_id` inside the GLB — the single source of truth for the 3D picker (populated by admin muscle management).
- `content_versions` records semantic version + reviewer + reviewed_at for exercises/tutorials (content-quality audit trail).
- `workout_history` is a denormalized snapshot written on session completion for fast analytics; `workout_sessions`/`workout_sets` remain transactional source data.
- Soft delete: `exercises.deleted_at`, `workout_plans.deleted_at` (tombstone for referential audit); user account deletion hard-deletes personal rows via edge function cascade after retention window.
- All user-owned tables carry `user_id uuid references auth.users` + RLS `using (auth.uid() = user_id)`.
- `subscriptions`, `subscription_events`, `user_entitlements`, `admin_users`, `audit_logs`: **no public/client policies** — service role only (via edge functions).

Full DDL: `supabase/migrations/0001_init.sql` (authoritative). Human reference: `DATABASE_SCHEMA.md`.
