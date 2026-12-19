// Supabase Edge Function: revenuecat-webhook
// Deploy: supabase functions deploy revenuecat-webhook --no-verify-jwt
// Secrets: supabase secrets set REVENUECAT_WEBHOOK_AUTHORIZATION=...
//
// Verifies the webhook, normalizes the event, and upserts
//   subscription_events (idempotency) + user_entitlements (server truth).
// Clients poll GET /v1/subscriptions/status — they never parse RevenueCat.

import { createClient } from 'npm:@supabase/supabase-js@2';
import { timingSafeEqual, isValidEvent, normalize } from '../_shared/revenuecat.ts';

const encoder = new TextEncoder();

async function hmacSha256(secret: string, message: string): Promise<string> {
  const key = await crypto.subtle.importKey(
    'raw',
    encoder.encode(secret),
    { name: 'HMAC', hash: 'SHA-256' },
    false,
    ['sign'],
  );
  const sig = await crypto.subtle.sign('HMAC', key, encoder.encode(message));
  return Array.from(new Uint8Array(sig))
    .map((b) => b.toString(16).padStart(2, '0'))
    .join('');
}

function json(body: unknown, status = 200): Response {
  return new Response(JSON.stringify(body), {
    status,
    headers: { 'content-type': 'application/json' },
  });
}

Deno.serve(async (req: Request) => {
  if (req.method !== 'POST') return json({ error: 'method_not_allowed' }, 405);

  const secret = Deno.env.get('REVENUECAT_WEBHOOK_AUTHORIZATION');
  if (!secret) {
    console.error('REVENUECAT_WEBHOOK_AUTHORIZATION not configured');
    return json({ error: 'server_misconfigured' }, 500);
  }

  const raw = await req.text();

  // RevenueCat sends `Authorization: <secret>` (we configure the webhook URL
  // header in the RevenueCat dashboard). Accept exact-match headers.
  const provided = req.headers.get('authorization') ?? '';
  const expectedPlain = timingSafeEqual(provided, secret);
  const expectedHmac = timingSafeEqual(
    await hmacSha256(secret, raw),
    provided.startsWith('sha256=') ? provided.slice(7) : '',
  );
  if (!expectedPlain && !expectedHmac) {
    return json({ error: 'unauthorized' }, 401);
  }

  let body: unknown;
  try {
    body = JSON.parse(raw);
  } catch {
    return json({ error: 'invalid_json' }, 400);
  }
  if (!isValidEvent(body)) return json({ error: 'invalid_event' }, 400);

  const normalized = normalize(body);
  if (!normalized) {
    // event for a non-UUID app_user_id (e.g. anonymous RC id) — ack, ignore
    return json({ ok: true, ignored: true });
  }

  const supabase = createClient(
    Deno.env.get('SUPABASE_URL')!,
    Deno.env.get('SUPABASE_SERVICE_ROLE_KEY')!,
    { auth: { persistSession: false } },
  );

  // 1) idempotency — replay protection (primary key on event_id)
  const { data: existing } = await supabase
    .from('subscription_events')
    .select('event_id')
    .eq('event_id', normalized.eventId)
    .maybeSingle();
  if (existing) return json({ ok: true, duplicate: true });

  const { error: eventError } = await supabase.from('subscription_events').insert({
    event_id: normalized.eventId,
    revenuecat_event_type: normalized.eventType,
    entitlement: 'premium',
    app_user_id: normalized.appUserId,
    product_id: normalized.productId,
    store: normalized.store,
    entitlement_active: normalized.active,
    entitlement_expires_at: normalized.expiresAt,
    raw_event: body as Record<string, unknown>,
    processed_at: new Date().toISOString(),
  });
  if (eventError) {
    console.error('subscription_events insert', eventError.message);
    return json({ error: 'persist_failed' }, 500);
  }

  // 2) entitlement upsert (server-side truth)
  const { error: entError } = await supabase.from('user_entitlements').upsert(
    {
      user_id: normalized.appUserId,
      entitlement: 'premium',
      active: normalized.active,
      expires_at: normalized.expiresAt,
      source: 'revenuecat',
      updated_at: new Date().toISOString(),
    },
    { onConflict: 'user_id,entitlement' },
  );
  if (entError) {
    console.error('user_entitlements upsert', entError.message);
    return json({ error: 'persist_failed' }, 500);
  }

  return json({ ok: true });
});
