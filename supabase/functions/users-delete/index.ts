// Supabase Edge Function: users-delete
// Deploy: supabase functions deploy users-delete  (JWT verified — user session required)
//
// Account deletion (GDPR / app-store requirement):
//  1. caller must be authenticated; a user can only delete THEMSELVES
//     (an admin actor is allowed via admin_users check)
//  2. anonymize profile (PII scrubbed), soft-delete owned rows
//  3. schedule RevenueCat anonymous-alias conversion is out of scope here —
//     documented as a follow-up webhook in docs/DATA_PRIVACY.md
//  4. all writes are performed with the service-role client; RLS bypassed
//     only after the identity checks below.

import { createClient } from 'npm:@supabase/supabase-js@2';

function json(body: unknown, status = 200): Response {
  return new Response(JSON.stringify(body), {
    status,
    headers: { 'content-type': 'application/json' },
  });
}

Deno.serve(async (req: Request) => {
  if (req.method !== 'POST') return json({ error: 'method_not_allowed' }, 405);

  const supabaseUrl = Deno.env.get('SUPABASE_URL')!;
  const serviceKey = Deno.env.get('SUPABASE_SERVICE_ROLE_KEY')!;
  const anonKey = Deno.env.get('SUPABASE_ANON_KEY')!;

  // authenticate the caller from their JWT
  const authHeader = req.headers.get('authorization') ?? '';
  const token = authHeader.replace(/^Bearer\s+/i, '');
  if (!token) return json({ error: 'unauthorized' }, 401);

  const caller = createClient(supabaseUrl, anonKey, {
    global: { headers: { Authorization: `Bearer ${token}` } },
    auth: { persistSession: false },
  });
  const {
    data: { user },
    error,
  } = await caller.auth.getUser();
  if (error || !user) return json({ error: 'unauthorized' }, 401);

  let targetId = user.id;
  const body = await req.json().catch(() => ({}) as Record<string, unknown>);
  if (typeof body.user_id === 'string' && body.user_id !== user.id) {
    // admin path: verify the caller holds an admin role
    const admin = createClient(supabaseUrl, serviceKey, { auth: { persistSession: false } });
    const { data: adminRow } = await admin
      .from('admin_users')
      .select('role')
      .eq('user_id', user.id)
      .eq('status', 'active')
      .maybeSingle();
    if (!adminRow || !['editor', 'owner'].includes(adminRow.role)) {
      return json({ error: 'forbidden' }, 403);
    }
    targetId = body.user_id;
  }

  const admin = createClient(supabaseUrl, serviceKey, { auth: { persistSession: false } });

  // idempotent: already-deleted profiles are a no-op success
  const { data: profile } = await admin
    .from('profiles')
    .select('id, deleted_at')
    .eq('id', targetId)
    .maybeSingle();
  if (!profile) return json({ ok: true, already_deleted: true });
  if (profile.deleted_at) return json({ ok: true, already_deleted: true });

  const now = new Date().toISOString();

  // PII scrub — keep the row for referential integrity of historical data
  const { error: profileError } = await admin
    .from('profiles')
    .update({
      display_name: 'Deleted user',
      email: `deleted+${targetId}@example.invalid`,
      avatar_url: null,
      deleted_at: now,
      onboarding_completed: false,
      updated_at: now,
    })
    .eq('id', targetId);
  if (profileError) return json({ error: 'scrub_failed' }, 500);

  // soft-delete user content (history stays for aggregate analytics)
  await admin
    .from('workout_plans')
    .update({ deleted_at: now })
    .eq('user_id', targetId)
    .is('deleted_at', null);
  await admin.from('user_favorites').delete().eq('user_id', targetId);
  await admin.from('user_measurements').delete().eq('user_id', targetId);
  await admin.from('user_preferences').delete().eq('user_id', targetId);
  await admin.from('user_entitlements').delete().eq('user_id', targetId);
  await admin.from('onboarding_progress').delete().eq('user_id', targetId);
  await admin.from('push_subscriptions').delete().eq('user_id', targetId);
  await admin.from('notification_preferences').delete().eq('user_id', targetId);

  // revoke sessions
  await admin.auth.admin.signOut(targetId, 'global');

  console.log(
    JSON.stringify({ action: 'user.delete', target: targetId, actor: user.id, at: now }),
  );

  return json({ ok: true });
});
