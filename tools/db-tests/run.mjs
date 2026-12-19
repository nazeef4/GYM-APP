// ============================================================================
// FlexAnatomy DB test harness — runs against real PostgreSQL via PGlite.
// Covers: migration integrity (35 tables, RLS enabled), seed data,
// RLS isolation (authorized + unauthorized), triggers, RPCs.
// Execute: npm install && npm test
// ============================================================================
import { PGlite } from '@electric-sql/pglite';
import { readFileSync } from 'node:fs';
import { fileURLToPath } from 'node:url';
import { dirname, join } from 'node:path';

const root = join(dirname(fileURLToPath(import.meta.url)), '..', '..');
const migration = readFileSync(join(root, 'supabase', 'migrations', '0001_init.sql'), 'utf8');
const seed = readFileSync(join(root, 'supabase', 'seed.sql'), 'utf8');

const REQUIRED_TABLES = [
  'profiles','user_preferences','user_goals','body_regions','muscle_groups','muscles',
  'muscle_mesh_mappings','exercises','exercise_muscles','equipment','exercise_equipment',
  'exercise_media','exercise_animations','exercise_tutorials','exercise_steps','workout_plans',
  'workout_plan_exercises','workout_sessions','workout_session_exercises','workout_sets',
  'workout_history','user_favorites','user_measurements','user_progress','achievements',
  'user_achievements','notifications','notification_preferences','subscriptions',
  'subscription_events','user_entitlements','exercise_feedback','admin_users','audit_logs',
  'content_versions'
];

let pass = 0, fail = 0;
const failures = [];
function ok(name, cond, detail = '') {
  if (cond) { pass++; console.log(`  ✓ ${name}`); }
  else { fail++; failures.push(name + (detail ? ` — ${detail}` : '')); console.log(`  ✗ ${name}${detail ? ` — ${detail}` : ''}`); }
}
async function rows(db, sql, params = []) { return (await db.query(sql, params)).rows; }
async function count(db, sql, params = []) { return Number((await rows(db, sql, params))[0].c); }

const db = new PGlite();

// ---------- auth stub (mirrors Supabase's auth schema + JWT claim) ----------
await db.exec(`
  create schema if not exists auth;
  create table if not exists auth.users (
    id uuid primary key default gen_random_uuid(),
    email text,
    raw_user_meta_data jsonb not null default '{}',
    created_at timestamptz not null default now()
  );
  create or replace function auth.uid()
  returns uuid language sql stable as $$
    select nullif(current_setting('request.jwt.claim.sub', true), '')::uuid
  $$;
  grant usage on schema auth to public;
  grant execute on all functions in schema auth to public;
`);

const safeExec = async (label, sql) => {
  try { await db.exec(sql); return true; }
  catch (e) {
    ok(label, false, e.message);
    try { await db.exec('rollback'); } catch { /* not in txn */ }
    return false;
  }
};

console.log('\n== T1: migration integrity ==');
const migrated = await safeExec('0001_init.sql applies cleanly', migration);
if (!migrated) { console.log('\nAborting: migration failed.'); process.exit(1); }

const tables = (await rows(db,
  `select tablename from pg_tables where schemaname='public' and tablename <> 'pg_stat'`))
  .map(r => r.tablename).sort();
const missing = REQUIRED_TABLES.filter(t => !tables.includes(t));
ok(`all 35 required tables exist (found ${tables.length})`, missing.length === 0, missing.join(','));

const noRls = (await rows(db,
  `select c.relname from pg_class c join pg_namespace n on n.oid=c.relnamespace
   where n.nspname='public' and c.relkind='r' and not c.relrowsecurity
     and c.relname = any($1)`, [REQUIRED_TABLES])).map(r => r.relname);
ok('RLS enabled on all 35 tables', noRls.length === 0, noRls.join(','));

const orphanPolicies = (await rows(db,
  `select count(*) c from pg_policies where schemaname='public'
    and tablename not like 'pg_%'`))[0].c;
ok('policies defined', Number(orphanPolicies) > 30, `only ${orphanPolicies}`);

console.log('\n== T2: seed data ==');
const seeded = await safeExec('seed.sql applies cleanly', seed);
if (!seeded) { console.log('\nAborting: seed failed.'); process.exit(1); }

// a draft exercise to prove publication filtering is enforced
await db.query(`insert into exercises (slug,name,description,difficulty,category,status)
                values ('draft-move','Draft Move','unpublished','beginner','strength','draft')
                on conflict (slug) do nothing`);

ok('26 muscles', await count(db, `select count(*) c from muscles`) === 26,
   String(await count(db, `select count(*) c from muscles`)));
ok('6 muscle groups / 5 body regions',
   await count(db, `select count(*) c from muscle_groups`) === 6 &&
   await count(db, `select count(*) c from body_regions`) === 5);
ok('10 equipment categories', await count(db, `select count(*) c from equipment`) === 10);
ok('36 published exercises', await count(db,
   `select count(*) c from exercises where status='published'`) === 36,
   String(await count(db, `select count(*) c from exercises where status='published'`)));
ok('every published exercise has ≥1 primary muscle', await count(db, `
   select count(*) c from exercises e
   where e.status='published' and not exists (select 1 from exercise_muscles em
                     where em.exercise_id=e.id and em.role='primary')`) === 0);
ok('every published exercise has ≥1 equipment', await count(db, `
   select count(*) c from exercises e
   where e.status='published' and not exists (select 1 from exercise_equipment ee where ee.exercise_id=e.id)`) === 0);
ok('every published exercise has an approved tutorial with steps', await count(db, `
   select count(*) c from exercises e
   where e.status='published' and not exists (select 1 from exercise_tutorials t
                     join exercise_steps s on s.tutorial_id=t.id
                     where t.exercise_id=e.id and t.review_status='approved')`) === 0);
ok('every published exercise has low/standard/high animation assets', await count(db, `
   select count(*) c from exercises e
   where e.status='published' and (select count(*) from exercise_animations a where a.exercise_id=e.id) <> 3`) === 0);
ok('every muscle maps to ≥1 3D mesh', await count(db, `
   select count(*) c from muscles m
   where not exists (select 1 from muscle_mesh_mappings mm where mm.muscle_id=m.id)`) === 0);
ok('muscle→exercise coverage: biceps targeted', await count(db, `
   select count(*) c from exercise_muscles em join muscles m on m.id=em.muscle_id
   where m.slug='biceps-brachii'`) >= 3);

// ---------- RLS role setup ----------
console.log('\n== T3: RLS isolation (authorized vs unauthorized) ==');
await db.exec(`
  do $$ begin
    if not exists (select 1 from pg_roles where rolname='app_user') then
      create role app_user nologin;
    end if;
  end $$;
  grant usage on schema public to app_user;
  grant usage on schema auth to app_user;
  grant select, insert, update, delete on all tables in schema public to app_user;
  grant execute on all functions in schema public to app_user;
  grant execute on all functions in schema auth to app_user;
`);

const USER_A = 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa';
const USER_B = 'bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb';
// create two real users through the trigger path
for (const [id, email, name] of [[USER_A,'a@test.dev','User A'],[USER_B,'b@test.dev','User B']]) {
  await db.query(`insert into auth.users (id,email,raw_user_meta_data) values ($1,$2,$3::jsonb)
                  on conflict (id) do nothing`, [id, email, JSON.stringify({ display_name: name })]);
}
ok('auth trigger bootstraps profile + preferences', await count(db,
   `select count(*) c from profiles`) === 2 &&
   await count(db, `select count(*) c from user_preferences`) === 2);

// run everything below as the unprivileged role with a JWT claim
const asUser = async (uid, fn) => {
  await db.exec(`set role app_user`);
  try { await db.query(`select set_config('request.jwt.claim.sub', $1, false)`, [uid]); return await fn(); }
  finally {
    try { await db.exec(`reset role`); } catch { /* role already reset */ }
    try { await db.query(`select set_config('request.jwt.claim.sub', '', false)`); } catch { /* noop */ }
  }
};
const expectDenied = async (name, uid, sql, params = []) => {
  try {
    await asUser(uid, () => db.query(sql, params));
    ok(name, false, 'statement unexpectedly succeeded');
  } catch (e) {
    ok(name, /row-level security|not authorized/i.test(e.message), e.message.slice(0, 90));
  }
};

// profiles
let r = await asUser(USER_A, () => rows(db, `select id from profiles`));
ok('A sees only own profile', r.length === 1 && r[0].id === USER_A, JSON.stringify(r));
r = await asUser(USER_A, () => db.query(`update profiles set display_name='hacked' where id=$1`, [USER_B]));
ok("A cannot update B's profile (0 rows)", r.affectedRows === 0 || r.affectedRows === undefined
   || (await count(db, `select count(*) c from profiles where display_name='hacked'`)) === 0);

// content
r = await asUser(USER_A, () => rows(db, `select count(*) c from exercises`));
ok('public reads 36 published, draft hidden', Number(r[0].c) === 36, r[0].c);
await expectDenied('A cannot insert exercises', USER_A,
  `insert into exercises (slug,name,description,difficulty,category) values ('x','X','d','beginner','strength')`);
r = await asUser(USER_A, () => db.query(`delete from exercises`));
ok('A delete affects 0 exercise rows (no delete policy)', Number(r.affectedRows) === 0, String(r.affectedRows));

// subscription & admin surfaces — no client policies at all
r = await asUser(USER_A, () => rows(db, `select count(*) c from subscriptions`));
ok('subscriptions invisible to client role', Number(r[0].c) === 0);
await expectDenied('subscriptions not client-insertable', USER_A,
  `insert into subscriptions (user_id,status) values ($1,'active')`, [USER_A]);
r = await asUser(USER_A, () => rows(db, `select count(*) c from user_entitlements`));
ok('user_entitlements invisible to client role', Number(r[0].c) === 0);
r = await asUser(USER_A, () => rows(db, `select count(*) c from admin_users`));
ok('admin_users invisible to client role', Number(r[0].c) === 0);
r = await asUser(USER_A, () => rows(db, `select count(*) c from audit_logs`));
ok('audit_logs invisible to client role', Number(r[0].c) === 0);
await expectDenied('audit_logs not client-insertable', USER_A,
  `insert into audit_logs (action) values ('evil')`);

// workout plan isolation
const PLAN_1 = 'cccccccc-cccc-4ccc-8ccc-cccccccccccc';
await asUser(USER_A, () => db.query(
  `insert into workout_plans (id,user_id,name) values ($1,$2,'A plan')`, [PLAN_1, USER_A]));
r = await asUser(USER_B, () => rows(db, `select count(*) c from workout_plans`));
ok("B cannot see A's plan", Number(r[0].c) === 0, r[0].c);
r = await asUser(USER_A, () => rows(db, `select count(*) c from workout_plans`));
ok("A sees own plan", Number(r[0].c) === 1);
await expectDenied("B cannot insert child rows into A's plan", USER_B,
  `insert into workout_plan_exercises (plan_id,exercise_id) values ($1,(select id from exercises limit 1))`,
  [PLAN_1]);

// full session chain isolation
const SESS = 'dddddddd-dddd-4ddd-8ddd-dddddddddddd';
const WSE   = 'eeeeeeee-eeee-4eee-8eee-eeeeeeeeeeee';
await asUser(USER_A, async () => {
  await db.query(`insert into workout_sessions (id,user_id,title) values ($1,$2,'Push')`, [SESS, USER_A]);
  await db.query(`insert into workout_session_exercises (id,session_id,exercise_id)
                  values ($1,$2,(select id from exercises where slug='barbell-bench-press'))`, [WSE, SESS]);
  await db.query(`insert into workout_sets (session_exercise_id,set_number,reps,weight_kg)
                  values ($1,1,8,60),($1,2,8,60),($1,3,8,60)`, [WSE]);
});
r = await asUser(USER_B, () => rows(db, `select count(*) c from workout_sets`));
ok("B cannot see A's workout sets", Number(r[0].c) === 0, r[0].c);
await expectDenied("B cannot insert sets into A's session", USER_B,
  `insert into workout_sets (session_exercise_id,set_number,reps,weight_kg) values ($1,4,5,100)`, [WSE]);

// admin elevation via is_admin()
r = await asUser(USER_A, () => rows(db, `select public.is_admin() a`));
ok('normal user is not admin', r[0].a === false);
await db.query(`insert into admin_users (user_id,role) values ($1,'editor')`, [USER_B]);
r = await asUser(USER_B, () => rows(db, `select public.is_admin() a`));
ok('active admin_users row grants is_admin()', r[0].a === true);
r = await asUser(USER_A, () => rows(db, `select count(*) c from exercises where status='draft'`));
ok('non-admin sees 0 draft exercises', Number(r[0].c) === 0, r[0].c);
r = await asUser(USER_B, () => rows(db, `select count(*) c from exercises where status='draft'`));
ok('admin sees the draft exercise', Number(r[0].c) === 1, r[0].c);

console.log('\n== T4: RPCs ==');
const pecId = (await rows(db, `select id from muscles where slug='pectoralis-major'`))[0].id;
r = await asUser(USER_A, () => rows(db, `select exercise_id, role from public.muscle_exercises($1)`, [pecId]));
ok('muscle_exercises returns chest exercises (≥4)', r.length >= 4, `got ${r.length}`);
ok('muscle_exercises orders primary first', r[0].role === 'primary');

// volume = Σ reps×weight over non-warmup sets = 3×8×60 = 1440
r = await asUser(USER_A, () => rows(db, `select * from public.complete_session($1)`, [SESS]));
ok('complete_session by owner succeeds', r.length === 1, JSON.stringify(r[0] ?? null));
ok('volume formula Σ(reps×weight) = 1440', Number(r[0]?.total_volume_kg) === 1440, String(r[0]?.total_volume_kg));
ok('history set_count = 3', Number(r[0]?.set_count) === 3, String(r[0]?.set_count));
ok('history records muscle snapshot', Array.isArray(r[0]?.muscle_slug_snapshot) && r[0].muscle_slug_snapshot.includes('pectoralis-major'));
r = await rows(db, `select status from workout_sessions where id=$1`, [SESS]);
ok('session marked completed', r[0].status === 'completed');

await expectDenied("complete_session denied for non-owner", USER_B,
  `select * from public.complete_session($1)`, [SESS]);

// idempotent re-complete → single history row
await asUser(USER_A, async () => {
  try { await db.query(`select public.complete_session($1)`, [SESS]); } catch { /* already completed */ }
});
ok('workout_history unique per session', await count(db,
  `select count(*) c from workout_history where session_id=$1`, [SESS]) === 1);

console.log(`\n${'='.repeat(50)}\nRESULTS: ${pass} passed, ${fail} failed`);
if (failures.length) { console.log('Failures:'); failures.forEach(f => console.log('  - ' + f)); process.exit(1); }
