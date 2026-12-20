-- ============================================================================
-- FlexAnatomy — 0001_init.sql
-- Authoritative schema: 35 tables, FK integrity, constraints, indexes, RLS.
-- Target: PostgreSQL 15+ (Supabase). Applied via `supabase db reset` / CI.
-- ============================================================================
-- gen_random_uuid() is core since PostgreSQL 13 — no pgcrypto dependency.

-- ============================================================================
-- 0. Shared helpers
-- ============================================================================
create or replace function public.set_updated_at()
returns trigger language plpgsql as $$
begin
  new.updated_at = now();
  return new;
end;
$$;

-- ============================================================================
-- 1. Identity & preferences
-- ============================================================================
create table public.profiles (
  id              uuid primary key references auth.users(id) on delete cascade,
  display_name    text not null check (char_length(display_name) between 1 and 80),
  email           text not null unique,
  date_of_birth   date,
  height_cm       numeric(5,1) check (height_cm is null or (height_cm >= 50 and height_cm <= 260)),
  weight_kg       numeric(5,1) check (weight_kg is null or (weight_kg >= 20 and weight_kg <= 400)),
  experience_level text check (experience_level in ('beginner','intermediate','advanced')),
  training_location text check (training_location in ('home','gym','both')),
  avatar_url      text,
  is_guest        boolean not null default false,
  consented_at    timestamptz,
  deleted_at      timestamptz,
  created_at      timestamptz not null default now(),
  updated_at      timestamptz not null default now()
);
create index profiles_deleted_at_idx on public.profiles (deleted_at);

create table public.user_preferences (
  user_id               uuid primary key references public.profiles(id) on delete cascade,
  theme                 text not null default 'dark' check (theme in ('dark','light','system')),
  units                 text not null default 'metric' check (units in ('metric','imperial')),
  preferred_equipment   text[] not null default '{}',
  preferred_workout_duration_min int check (preferred_workout_duration_min is null or (preferred_workout_duration_min >= 5 and preferred_workout_duration_min <= 240)),
  weekly_workout_frequency int check (weekly_workout_frequency is null or (weekly_workout_frequency >= 1 and weekly_workout_frequency <= 14)),
  haptics_enabled       boolean not null default true,
  reduce_motion         boolean not null default false,
  limitations           text,                          -- voluntary, user-provided
  created_at            timestamptz not null default now(),
  updated_at            timestamptz not null default now()
);

create table public.user_goals (
  id           uuid primary key default gen_random_uuid(),
  user_id      uuid not null references public.profiles(id) on delete cascade,
  goal_type    text not null check (goal_type in ('muscle_building','weight_management','strength','general_fitness','endurance','flexibility')),
  target_text  text,
  is_primary   boolean not null default false,
  created_at   timestamptz not null default now(),
  updated_at   timestamptz not null default now(),
  unique (user_id, goal_type)
);
create index user_goals_user_idx on public.user_goals (user_id);

-- ============================================================================
-- 2. Anatomy reference data (public read)
-- ============================================================================
create table public.body_regions (
  id          uuid primary key default gen_random_uuid(),
  slug        text not null unique,
  name        text not null,
  sort_order  int not null default 0
);

create table public.muscle_groups (
  id            uuid primary key default gen_random_uuid(),
  body_region_id uuid not null references public.body_regions(id),
  slug          text not null unique,
  name          text not null,
  description   text,
  sort_order    int not null default 0
);
create index muscle_groups_region_idx on public.muscle_groups (body_region_id);

create table public.muscles (
  id               uuid primary key default gen_random_uuid(),
  muscle_group_id  uuid not null references public.muscle_groups(id),
  slug             text not null unique,
  name             text not null,
  side             text not null default 'both' check (side in ('both','left','right')),
  description      text not null default '',
  function_text    text,
  sort_order       int not null default 0,
  created_at       timestamptz not null default now(),
  updated_at       timestamptz not null default now()
);
create index muscles_group_idx on public.muscles (muscle_group_id);

create table public.muscle_mesh_mappings (
  id           uuid primary key default gen_random_uuid(),
  muscle_id    uuid not null references public.muscles(id) on delete cascade,
  asset_key    text not null default 'anatomy_v1',      -- which GLB bundle
  mesh_name    text not null,                           -- mesh node name inside GLB
  gltf_node_id text,                                    -- optional numeric/node path
  created_at   timestamptz not null default now(),
  unique (asset_key, mesh_name)
);
create index muscle_mesh_mappings_muscle_idx on public.muscle_mesh_mappings (muscle_id);

-- ============================================================================
-- 3. Exercise library (public read when published)
-- ============================================================================
create table public.equipment (
  id         uuid primary key default gen_random_uuid(),
  slug       text not null unique,
  name       text not null,
  category   text not null check (category in ('bodyweight','dumbbells','barbells','resistance_bands','cable_machines','smith_machines','weight_machines','kettlebells','pull_up_bars','gym_benches')),
  sort_order int not null default 0
);

create table public.exercises (
  id                 uuid primary key default gen_random_uuid(),
  slug               text not null unique,
  name               text not null,
  description        text not null,
  difficulty         text not null check (difficulty in ('beginner','intermediate','advanced')),
  category           text not null check (category in ('strength','hypertrophy','endurance','flexibility','cardio','warmup')),
  thumbnail_url      text,
  video_url          text,
  animation_asset_key text,
  equipment_other    text,
  recommended_sets   int not null default 3 check (recommended_sets between 1 and 30),
  recommended_reps   int not null default 10 check (recommended_reps between 1 and 200),
  rest_seconds       int not null default 60 check (rest_seconds between 0 and 1800),
  popularity_score   numeric(6,2) not null default 0,
  is_premium         boolean not null default false,
  content_version    text not null default '1.0.0',
  status             text not null default 'draft' check (status in ('draft','published','archived')),
  created_at         timestamptz not null default now(),
  updated_at         timestamptz not null default now(),
  deleted_at         timestamptz
);
create index exercises_status_idx on public.exercises (status) where deleted_at is null;
create index exercises_difficulty_idx on public.exercises (difficulty);
create index exercises_popularity_idx on public.exercises (popularity_score desc);
create index exercises_search_idx on public.exercises
  using gin (to_tsvector('english', name || ' ' || description));

create table public.exercise_muscles (
  id           uuid primary key default gen_random_uuid(),
  exercise_id  uuid not null references public.exercises(id) on delete cascade,
  muscle_id    uuid not null references public.muscles(id) on delete cascade,
  role         text not null check (role in ('primary','secondary')),
  side         text not null default 'both' check (side in ('both','left','right')),
  unique (exercise_id, muscle_id, role, side)
);
create index exercise_muscles_muscle_idx on public.exercise_muscles (muscle_id);
create index exercise_muscles_exercise_idx on public.exercise_muscles (exercise_id);

create table public.exercise_equipment (
  exercise_id uuid not null references public.exercises(id) on delete cascade,
  equipment_id uuid not null references public.equipment(id) on delete cascade,
  is_alternative boolean not null default false,
  primary key (exercise_id, equipment_id)
);

create table public.exercise_media (
  id           uuid primary key default gen_random_uuid(),
  exercise_id  uuid not null references public.exercises(id) on delete cascade,
  media_type   text not null check (media_type in ('thumbnail','image','video','model')),
  url          text not null,
  cdn_key      text,
  width int, height int,
  duration_seconds numeric(6,1),
  sort_order   int not null default 0,
  created_at   timestamptz not null default now()
);
create index exercise_media_exercise_idx on public.exercise_media (exercise_id);

create table public.exercise_animations (
  id                 uuid primary key default gen_random_uuid(),
  exercise_id        uuid not null references public.exercises(id) on delete cascade,
  asset_key          text not null,               -- GLB file key in R2/CDN
  clip_name          text not null default 'Clip',
  skeleton_name      text,
  duration_seconds   numeric(6,2) not null default 0,
  camera_preset      text not null default 'front' check (camera_preset in ('front','side','three_quarter','top')),
  quality_tier       text not null default 'standard' check (quality_tier in ('low','standard','high')),
  version            text not null default '1',
  created_at         timestamptz not null default now(),
  unique (exercise_id, asset_key, quality_tier)
);

create table public.exercise_tutorials (
  id                uuid primary key default gen_random_uuid(),
  exercise_id       uuid not null references public.exercises(id) on delete cascade,
  title             text not null,
  starting_position text not null,
  breathing         text not null,
  posture_guidance  text,
  common_mistakes   jsonb not null default '[]',
  safety_notes      text not null default '',
  beginner_modification text,
  review_status     text not null default 'pending' check (review_status in ('pending','approved','rejected')),
  reviewed_by       text,
  reviewed_at       timestamptz,
  created_at        timestamptz not null default now(),
  updated_at        timestamptz not null default now(),
  unique (exercise_id)
);

create table public.exercise_steps (
  id           uuid primary key default gen_random_uuid(),
  tutorial_id  uuid not null references public.exercise_tutorials(id) on delete cascade,
  step_number  int not null check (step_number >= 1),
  instruction  text not null,
  unique (tutorial_id, step_number)
);

-- ============================================================================
-- 4. Workout planning & tracking (user-owned, RLS)
-- ============================================================================
create table public.workout_plans (
  id           uuid primary key default gen_random_uuid(),
  user_id      uuid not null references public.profiles(id) on delete cascade,
  name         text not null check (char_length(name) between 1 and 100),
  description  text,
  template_key text,                               -- push_day, pull_day, ...
  is_template  boolean not null default false,
  is_premium   boolean not null default false,
  sort_order   int not null default 0,
  deleted_at   timestamptz,
  created_at   timestamptz not null default now(),
  updated_at   timestamptz not null default now()
);
create index workout_plans_user_idx on public.workout_plans (user_id) where deleted_at is null;

create table public.workout_plan_exercises (
  id           uuid primary key default gen_random_uuid(),
  plan_id      uuid not null references public.workout_plans(id) on delete cascade,
  exercise_id  uuid not null references public.exercises(id),
  sort_order   int not null default 0,
  target_sets  int not null default 3 check (target_sets between 1 and 30),
  target_reps  int not null default 10 check (target_reps between 1 and 200),
  target_weight_kg numeric(6,1) check (target_weight_kg is null or target_weight_kg >= 0),
  rest_seconds int not null default 60 check (rest_seconds between 0 and 1800),
  notes        text,
  created_at   timestamptz not null default now(),
  unique (plan_id, exercise_id, sort_order)
);
create index wpe_plan_idx on public.workout_plan_exercises (plan_id);

create table public.workout_sessions (
  id             uuid primary key default gen_random_uuid(),
  user_id        uuid not null references public.profiles(id) on delete cascade,
  plan_id        uuid references public.workout_plans(id) on delete set null,
  title          text not null,
  status         text not null default 'active' check (status in ('active','paused','completed','abandoned')),
  started_at     timestamptz not null default now(),
  finished_at    timestamptz,
  duration_seconds int check (duration_seconds is null or duration_seconds >= 0),
  notes          text,
  created_at     timestamptz not null default now(),
  updated_at     timestamptz not null default now()
);
create index workout_sessions_user_idx on public.workout_sessions (user_id, started_at desc);

create table public.workout_session_exercises (
  id           uuid primary key default gen_random_uuid(),
  session_id   uuid not null references public.workout_sessions(id) on delete cascade,
  exercise_id  uuid not null references public.exercises(id),
  sort_order   int not null default 0,
  created_at   timestamptz not null default now(),
  unique (session_id, exercise_id, sort_order)
);
create index wse_session_idx on public.workout_session_exercises (session_id);

create table public.workout_sets (
  id              uuid primary key default gen_random_uuid(),
  session_exercise_id uuid not null references public.workout_session_exercises(id) on delete cascade,
  set_number      int not null check (set_number >= 1),
  reps            int not null check (reps between 0 and 1000),
  weight_kg       numeric(6,1) not null default 0 check (weight_kg >= 0),
  is_warmup       boolean not null default false,
  is_drop_set     boolean not null default false,
  rpe             numeric(2,1) check (rpe is null or (rpe >= 1 and rpe <= 10)),
  completed_at    timestamptz not null default now(),
  client_uuid     uuid,                            -- offline idempotency key
  created_at      timestamptz not null default now(),
  updated_at      timestamptz not null default now(),
  unique (session_exercise_id, set_number)
);
create index workout_sets_session_exercise_idx on public.workout_sets (session_exercise_id);
create unique index workout_sets_client_uuid_idx on public.workout_sets (client_uuid) where client_uuid is not null;

create table public.workout_history (
  id             uuid primary key default gen_random_uuid(),
  user_id        uuid not null references public.profiles(id) on delete cascade,
  session_id     uuid not null references public.workout_sessions(id) on delete cascade,
  workout_date   date not null,
  title          text not null,
  duration_seconds int not null default 0,
  total_volume_kg numeric(10,1) not null default 0,  -- Σ sets×reps×weight (completed, non-warmup)
  set_count      int not null default 0,
  exercise_count int not null default 0,
  muscle_slug_snapshot text[] not null default '{}',
  created_at     timestamptz not null default now(),
  unique (session_id)
);
create index workout_history_user_date_idx on public.workout_history (user_id, workout_date desc);

-- ============================================================================
-- 5. Personal data (user-owned, RLS)
-- ============================================================================
create table public.user_favorites (
  id          uuid primary key default gen_random_uuid(),
  user_id     uuid not null references public.profiles(id) on delete cascade,
  entity_type text not null check (entity_type in ('exercise','plan')),
  entity_id   uuid not null,
  created_at  timestamptz not null default now(),
  unique (user_id, entity_type, entity_id)
);
create index user_favorites_user_idx on public.user_favorites (user_id);

create table public.user_measurements (
  id          uuid primary key default gen_random_uuid(),
  user_id     uuid not null references public.profiles(id) on delete cascade,
  measured_on date not null default current_date,
  weight_kg   numeric(5,1) check (weight_kg is null or weight_kg >= 20),
  chest_cm    numeric(5,1) check (chest_cm is null or chest_cm >= 40),
  waist_cm    numeric(5,1) check (waist_cm is null or waist_cm >= 40),
  hips_cm     numeric(5,1) check (hips_cm is null or hips_cm >= 40),
  arm_cm      numeric(5,1) check (arm_cm is null or arm_cm >= 15),
  thigh_cm    numeric(5,1) check (thigh_cm is null or thigh_cm >= 20),
  notes       text,
  created_at  timestamptz not null default now(),
  unique (user_id, measured_on)
);

create table public.user_progress (
  id              uuid primary key default gen_random_uuid(),
  user_id         uuid not null references public.profiles(id) on delete cascade,
  metric          text not null check (metric in ('workout_count','streak_days','volume_kg','duration_minutes')),
  period_start    date not null,
  period_end      date not null,
  value           numeric(12,2) not null default 0,
  computed_at     timestamptz not null default now(),
  unique (user_id, metric, period_start, period_end),
  check (period_end >= period_start)
);
create index user_progress_user_metric_idx on public.user_progress (user_id, metric, period_start desc);

create table public.achievements (
  id          uuid primary key default gen_random_uuid(),
  slug        text not null unique,
  name        text not null,
  description text not null,
  icon_key    text,
  threshold   numeric(10,2),
  metric      text,
  sort_order  int not null default 0
);

create table public.user_achievements (
  id           uuid primary key default gen_random_uuid(),
  user_id      uuid not null references public.profiles(id) on delete cascade,
  achievement_id uuid not null references public.achievements(id) on delete cascade,
  earned_at    timestamptz not null default now(),
  unique (user_id, achievement_id)
);

create table public.notifications (
  id          uuid primary key default gen_random_uuid(),
  user_id     uuid not null references public.profiles(id) on delete cascade,
  category    text not null check (category in ('workout_reminder','streak','achievement','new_exercise','subscription','activity')),
  title       text not null,
  body        text not null,
  data        jsonb not null default '{}',
  read_at     timestamptz,
  scheduled_at timestamptz,
  sent_at     timestamptz,
  created_at  timestamptz not null default now()
);
create index notifications_user_idx on public.notifications (user_id, created_at desc);

create table public.notification_preferences (
  user_id             uuid primary key references public.profiles(id) on delete cascade,
  workout_reminders   boolean not null default true,
  streak_reminders    boolean not null default true,
  achievements        boolean not null default true,
  new_exercises       boolean not null default false,
  subscription        boolean not null default true,
  activity            boolean not null default true,
  quiet_hours_start   time,
  quiet_hours_end     time,
  updated_at          timestamptz not null default now()
);

-- ============================================================================
-- 6. Subscriptions (service-role only — NEVER client-readable)
-- ============================================================================
create table public.subscriptions (
  id                    uuid primary key default gen_random_uuid(),
  user_id               uuid not null references public.profiles(id) on delete cascade,
  provider              text not null default 'revenuecat' check (provider in ('revenuecat','stripe')),
  provider_customer_id  text,
  product_id            text,
  store                 text check (store in ('app_store','play_store','stripe','promotional')),
  period                text check (period in ('monthly','annual','weekly','lifetime')),
  original_purchase_at  timestamptz,
  expires_at            timestamptz,
  will_renew            boolean,
  unsubscribe_detected_at timestamptz,
  is_sandbox            boolean not null default false,
  status                text not null default 'inactive' check (status in ('inactive','active','grace','expired','refunded','billing_retry')),
  created_at            timestamptz not null default now(),
  updated_at            timestamptz not null default now()
);
create index subscriptions_user_idx on public.subscriptions (user_id);

create table public.subscription_events (
  id                uuid primary key default gen_random_uuid(),
  event_id          text not null unique,          -- provider event id → idempotency
  user_id           uuid references public.profiles(id) on delete cascade,
  event_type        text not null,
  payload           jsonb not null,
  signature_valid   boolean not null default false,
  processed_at      timestamptz,
  created_at        timestamptz not null default now()
);
create index subscription_events_user_idx on public.subscription_events (user_id, created_at desc);

create table public.user_entitlements (
  id            uuid primary key default gen_random_uuid(),
  user_id       uuid not null references public.profiles(id) on delete cascade,
  entitlement   text not null check (entitlement in ('premium','coach')),
  active        boolean not null default false,
  source        text not null default 'revenuecat',
  valid_until   timestamptz,
  updated_at    timestamptz not null default now(),
  unique (user_id, entitlement)
);

-- ============================================================================
-- 7. Feedback, admin, audit, content versioning
-- ============================================================================
create table public.exercise_feedback (
  id          uuid primary key default gen_random_uuid(),
  user_id     uuid not null references public.profiles(id) on delete cascade,
  exercise_id uuid not null references public.exercises(id) on delete cascade,
  rating      int not null check (rating between 1 and 5),
  comment     text,
  created_at  timestamptz not null default now(),
  unique (user_id, exercise_id)
);

create table public.admin_users (
  id           uuid primary key default gen_random_uuid(),
  user_id      uuid not null unique references auth.users(id) on delete cascade,
  role         text not null check (role in ('viewer','editor','owner')),
  mfa_enabled  boolean not null default false,
  status       text not null default 'active' check (status in ('active','suspended')),
  created_at   timestamptz not null default now(),
  updated_at   timestamptz not null default now()
);

create table public.audit_logs (
  id          uuid primary key default gen_random_uuid(),
  admin_id    uuid references public.admin_users(id) on delete set null,
  user_id     uuid references public.profiles(id) on delete set null,
  action      text not null,                       -- e.g. 'exercise.update'
  target_type text,
  target_id   text,
  metadata    jsonb not null default '{}',
  ip          inet,
  created_at  timestamptz not null default now()
);
create index audit_logs_created_idx on public.audit_logs (created_at desc);
create index audit_logs_admin_idx on public.audit_logs (admin_id, created_at desc);

create table public.content_versions (
  id             uuid primary key default gen_random_uuid(),
  entity_type    text not null check (entity_type in ('exercise','tutorial','plan')),
  entity_id      uuid not null,
  version        text not null,
  change_summary text,
  reviewer       text,
  reviewed_at    timestamptz,
  created_by     uuid references auth.users(id) on delete set null,
  created_at     timestamptz not null default now(),
  unique (entity_type, entity_id, version)
);

-- ============================================================================
-- 8. updated_at triggers
-- ============================================================================
create trigger set_updated_at before update on public.profiles             for each row execute function public.set_updated_at();
create trigger set_updated_at before update on public.user_preferences     for each row execute function public.set_updated_at();
create trigger set_updated_at before update on public.user_goals           for each row execute function public.set_updated_at();
create trigger set_updated_at before update on public.muscles              for each row execute function public.set_updated_at();
create trigger set_updated_at before update on public.exercises            for each row execute function public.set_updated_at();
create trigger set_updated_at before update on public.exercise_tutorials   for each row execute function public.set_updated_at();
create trigger set_updated_at before update on public.workout_plans        for each row execute function public.set_updated_at();
create trigger set_updated_at before update on public.workout_sessions     for each row execute function public.set_updated_at();
create trigger set_updated_at before update on public.workout_sets         for each row execute function public.set_updated_at();
create trigger set_updated_at before update on public.subscriptions        for each row execute function public.set_updated_at();
create trigger set_updated_at before update on public.user_entitlements    for each row execute function public.set_updated_at();
create trigger set_updated_at before update on public.admin_users          for each row execute function public.set_updated_at();
create trigger set_updated_at before update on public.notification_preferences for each row execute function public.set_updated_at();

-- ============================================================================
-- 9. New-user bootstrap: profile + preferences
-- ============================================================================
create or replace function public.handle_new_user()
returns trigger language plpgsql security definer set search_path = public as $$
begin
  insert into public.profiles (id, email, display_name, is_guest)
  values (
    new.id,
    coalesce(new.email, ''),
    coalesce(new.raw_user_meta_data->>'display_name', split_part(coalesce(new.email,'user'), '@', 1)),
    coalesce((new.raw_user_meta_data->>'is_guest')::boolean, false)
  )
  on conflict (id) do nothing;
  insert into public.user_preferences (user_id) values (new.id) on conflict do nothing;
  return new;
end;
$$;

create trigger on_auth_user_created
  after insert on auth.users
  for each row execute function public.handle_new_user();

-- ============================================================================
-- 10. Row Level Security
-- ============================================================================
-- (is_admin must exist before policies that reference it — defined after
--  admin_users above:)
create or replace function public.is_admin()
returns boolean language sql stable security definer set search_path = public as $$
  select exists (
    select 1 from public.admin_users a
    where a.user_id = auth.uid() and a.status = 'active'
  );
$$;

alter table public.profiles                enable row level security;
alter table public.user_preferences        enable row level security;
alter table public.user_goals              enable row level security;
alter table public.body_regions            enable row level security;
alter table public.muscle_groups           enable row level security;
alter table public.muscles                 enable row level security;
alter table public.muscle_mesh_mappings    enable row level security;
alter table public.exercises               enable row level security;
alter table public.exercise_muscles        enable row level security;
alter table public.equipment               enable row level security;
alter table public.exercise_equipment      enable row level security;
alter table public.exercise_media          enable row level security;
alter table public.exercise_animations     enable row level security;
alter table public.exercise_tutorials      enable row level security;
alter table public.exercise_steps          enable row level security;
alter table public.workout_plans           enable row level security;
alter table public.workout_plan_exercises  enable row level security;
alter table public.workout_sessions        enable row level security;
alter table public.workout_session_exercises enable row level security;
alter table public.workout_sets            enable row level security;
alter table public.workout_history         enable row level security;
alter table public.user_favorites          enable row level security;
alter table public.user_measurements       enable row level security;
alter table public.user_progress           enable row level security;
alter table public.achievements            enable row level security;
alter table public.user_achievements       enable row level security;
alter table public.notifications           enable row level security;
alter table public.notification_preferences enable row level security;
alter table public.subscriptions           enable row level security;
alter table public.subscription_events     enable row level security;
alter table public.user_entitlements       enable row level security;
alter table public.exercise_feedback       enable row level security;
alter table public.admin_users             enable row level security;
alter table public.audit_logs              enable row level security;
alter table public.content_versions        enable row level security;

-- Helper: ownership predicate
create or replace function public.owns_record(row_user_id uuid)
returns boolean language sql stable as $$
  select row_user_id = auth.uid()
$$;

-- --- Public reference data: anyone can read published/anatomical content -----
create policy pr_body_regions_read on public.body_regions for select using (true);
create policy pr_muscle_groups_read on public.muscle_groups for select using (true);
create policy pr_muscles_read on public.muscles for select using (true);
create policy pr_mesh_mappings_read on public.muscle_mesh_mappings for select using (true);
create policy pr_equipment_read on public.equipment for select using (true);
create policy pr_achievements_read on public.achievements for select using (true);
create policy pr_content_versions_read on public.content_versions for select using (true);

-- --- Exercises: public read when published; writes admin/service only --------
create policy pr_exercises_read on public.exercises for select
  using (status = 'published' and deleted_at is null or public.is_admin());
create policy pr_exercise_muscles_read on public.exercise_muscles for select using (true);
create policy pr_exercise_equipment_read on public.exercise_equipment for select using (true);
create policy pr_exercise_media_read on public.exercise_media for select using (true);
create policy pr_exercise_animations_read on public.exercise_animations for select using (true);
create policy pr_exercise_tutorials_read on public.exercise_tutorials for select
  using (review_status = 'approved' or public.is_admin());
create policy pr_exercise_steps_read on public.exercise_steps for select using (true);

-- --- Profiles: strictly private — own-row read/update/delete only ------------
create policy pr_profiles_select_own on public.profiles for select using (id = auth.uid());
create policy pr_profiles_update_own on public.profiles for update using (id = auth.uid());
create policy pr_profiles_delete_own on public.profiles for delete using (id = auth.uid());

-- --- User-owned tables: full CRUD for owner, no anon access ------------------
create policy pr_prefs_all_own on public.user_preferences
  for all using (public.owns_record(user_id)) with check (public.owns_record(user_id));
create policy pr_goals_all_own on public.user_goals
  for all using (public.owns_record(user_id)) with check (public.owns_record(user_id));
create policy pr_plans_all_own on public.workout_plans
  for all using (public.owns_record(user_id)) with check (public.owns_record(user_id));
create policy pr_sessions_all_own on public.workout_sessions
  for all using (public.owns_record(user_id)) with check (public.owns_record(user_id));
create policy pr_history_all_own on public.workout_history
  for all using (public.owns_record(user_id)) with check (public.owns_record(user_id));
create policy pr_favorites_all_own on public.user_favorites
  for all using (public.owns_record(user_id)) with check (public.owns_record(user_id));
create policy pr_measurements_all_own on public.user_measurements
  for all using (public.owns_record(user_id)) with check (public.owns_record(user_id));
create policy pr_progress_all_own on public.user_progress
  for all using (public.owns_record(user_id)) with check (public.owns_record(user_id));
create policy pr_user_achievements_all_own on public.user_achievements
  for all using (public.owns_record(user_id)) with check (public.owns_record(user_id));
create policy pr_notifications_all_own on public.notifications
  for all using (public.owns_record(user_id)) with check (public.owns_record(user_id));
create policy pr_notif_prefs_all_own on public.notification_preferences
  for all using (public.owns_record(user_id)) with check (public.owns_record(user_id));
create policy pr_feedback_all_own on public.exercise_feedback
  for all using (public.owns_record(user_id)) with check (public.owns_record(user_id));

-- Child tables owned via parent session/plan
create policy pr_plan_exercises_all on public.workout_plan_exercises
  for all using (exists (
    select 1 from public.workout_plans wp where wp.id = plan_id and wp.user_id = auth.uid()
  )) with check (exists (
    select 1 from public.workout_plans wp where wp.id = plan_id and wp.user_id = auth.uid()
  ));
create policy pr_session_exercises_all on public.workout_session_exercises
  for all using (exists (
    select 1 from public.workout_sessions ws where ws.id = session_id and ws.user_id = auth.uid()
  )) with check (exists (
    select 1 from public.workout_sessions ws where ws.id = session_id and ws.user_id = auth.uid()
  ));
create policy pr_sets_all on public.workout_sets
  for all using (exists (
    select 1 from public.workout_session_exercises wse
    join public.workout_sessions ws on ws.id = wse.session_id
    where wse.id = session_exercise_id and ws.user_id = auth.uid()
  )) with check (exists (
    select 1 from public.workout_session_exercises wse
    join public.workout_sessions ws on ws.id = wse.session_id
    where wse.id = session_exercise_id and ws.user_id = auth.uid()
  ));

-- --- Subscriptions / entitlements / events / admin / audit: NO client policies.
--     Only service_role (bypasses RLS) or security-definer edge functions touch them.
--     admin_users readable only via security-definer is_admin() / admin-api.

-- ============================================================================
-- 11. RPCs (versioned API surface for aggregate reads)
-- ============================================================================
create or replace function public.muscle_exercises(p_muscle_id uuid)
returns table (
  exercise_id uuid, slug text, name text, description text, difficulty text,
  category text, thumbnail_url text, role text, is_premium boolean,
  popularity_score numeric, recommended_sets int, recommended_reps int, rest_seconds int
)
language sql stable security definer set search_path = public as $$
  select e.id, e.slug, e.name, e.description, e.difficulty, e.category, e.thumbnail_url,
         em.role, e.is_premium, e.popularity_score, e.recommended_sets, e.recommended_reps, e.rest_seconds
  from exercise_muscles em
  join exercises e on e.id = em.exercise_id
  where em.muscle_id = p_muscle_id
    and e.status = 'published' and e.deleted_at is null
  order by em.role asc, e.popularity_score desc;
$$;

create or replace function public.complete_session(p_session_id uuid)
returns public.workout_history
language plpgsql security definer set search_path = public as $$
declare
  v_user uuid;
  v_session public.workout_sessions%rowtype;
  v_history public.workout_history%rowtype;
  v_volume numeric(10,1);
  v_sets int;
  v_exercises int;
  v_muscles text[];
begin
  select user_id into v_user from workout_sessions where id = p_session_id;
  if v_user is null or v_user <> auth.uid() then
    raise exception 'not authorized' using errcode = '42501';
  end if;

  select * into v_session from workout_sessions where id = p_session_id;
  if v_session.status not in ('active','paused') then
    raise exception 'session not completable' using errcode = 'P0001';
  end if;

  -- Volume formula (documented): Σ(reps × weight_kg) over completed, non-warmup sets.
  select coalesce(sum(ws.reps * ws.weight_kg), 0), count(*)
    into v_volume, v_sets
  from workout_sets ws
  join workout_session_exercises wse on wse.id = ws.session_exercise_id
  where wse.session_id = p_session_id and not ws.is_warmup;

  select count(distinct exercise_id) into v_exercises
  from workout_session_exercises where session_id = p_session_id;

  select coalesce(array_agg(distinct m.slug), '{}') into v_muscles
  from workout_session_exercises wse
  join exercise_muscles em on em.exercise_id = wse.exercise_id and em.role = 'primary'
  join muscles m on m.id = em.muscle_id
  where wse.session_id = p_session_id;

  update workout_sessions
    set status = 'completed', finished_at = now(),
        duration_seconds = coalesce(duration_seconds,
          floor(extract(epoch from (now() - started_at)))::int),
        updated_at = now()
    where id = p_session_id
    returning * into v_session;

  insert into workout_history
    (user_id, session_id, workout_date, title, duration_seconds,
     total_volume_kg, set_count, exercise_count, muscle_slug_snapshot)
  values
    (v_user, p_session_id, current_date, v_session.title,
     coalesce(v_session.duration_seconds, 0),
     v_volume, v_sets, v_exercises, v_muscles)
  on conflict (session_id) do update
    set total_volume_kg = excluded.total_volume_kg,
        set_count = excluded.set_count,
        exercise_count = excluded.exercise_count,
        muscle_slug_snapshot = excluded.muscle_slug_snapshot
  returning * into v_history;

  return v_history;
end;
$$;
