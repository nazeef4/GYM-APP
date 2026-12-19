/**
 * Pure logic for the RevenueCat webhook edge function.
 * No Deno APIs here — unit-tested in tools/edge-tests with Node/vitest.
 *
 * Security model:
 *  - HMAC-SHA256 over the raw body with `REVENUECAT_WEBHOOK_AUTHORIZATION`
 *    (from `supabase secrets set`) → constant-time compare.
 *  - Client premium flags are NEVER trusted (docs/SECURITY_POLICY.md §Monetization).
 *  - `event_id` is the idempotency key — replayed deliveries are no-ops.
 */

export interface RcEvent {
  api_version: string;
  event: {
    event_id: string;
    type: string; // INITIAL_PURCHASE | RENEWAL | CANCELLATION | EXPIRATION | SUBSCRIPTION_PAUSED | NON_RENEWING_PURCHASE | UNCANCELLATION
    app_user_id: string;
    product_id?: string;
    purchased_at_ms?: number;
    expiration_at_ms?: number | null;
    store?: string; // APP_STORE | PLAY_STORE | STRIPE | ...
    period_type?: string; // NORMAL | TRIAL | INTRO
    subscriber?: { entitlements?: Record<string, { expires_date_ms?: string | null }> };
  };
}

export interface NormalizedEntitlement {
  eventId: string;
  appUserId: string; // = Supabase auth user id (set at login via RevenueCat logIn)
  active: boolean;
  expiresAt: string | null; // ISO
  store: string | null;
  productId: string | null;
  eventType: string;
}

const ENTITLEMENT_ID = 'premium';

/** RevenueCat app_user_id must be a Supabase UUID — reject anything else early. */
const UUID_RE = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;

export function isValidEvent(body: unknown): body is RcEvent {
  if (typeof body !== 'object' || body === null) return false;
  const ev = (body as RcEvent).event;
  if (typeof ev !== 'object' || ev === null) return false;
  return (
    typeof ev.event_id === 'string' &&
    ev.event_id.length > 0 &&
    typeof ev.type === 'string' &&
    typeof ev.app_user_id === 'string'
  );
}

/** Map a RevenueCat webhook event to our normalized entitlement row. */
export function normalize(body: RcEvent): NormalizedEntitlement | null {
  const { event } = body;
  if (!UUID_RE.test(event.app_user_id)) return null; // not one of our users

  const expiresMs = event.expiration_at_ms ?? null;
  const entitlement = event.subscriber?.entitlements?.[ENTITLEMENT_ID];
  const entitlementExpires = entitlement?.expires_date_ms
    ? Number(entitlement.expires_date_ms)
    : null;

  // active = no expiry in the future OR an active entitlement window
  const effectiveExpiry = expiresMs ?? entitlementExpires;
  const active =
    event.type === 'INITIAL_PURCHASE' ||
    event.type === 'RENEWAL' ||
    event.type === 'UNCANCELLATION' ||
    event.type === 'NON_RENEWING_PURCHASE' ||
    (event.type !== 'EXPIRATION' &&
      effectiveExpiry !== null &&
      effectiveExpiry > Date.now());

  return {
    eventId: event.event_id,
    appUserId: event.app_user_id,
    active: event.type === 'EXPIRATION' ? false : active,
    expiresAt: effectiveExpiry ? new Date(effectiveExpiry).toISOString() : null,
    store: event.store ?? null,
    productId: event.product_id ?? null,
    eventType: event.type,
  };
}

/** Constant-time string comparison (no length short-circuit on content). */
export function timingSafeEqual(a: string, b: string): boolean {
  if (a.length !== b.length) {
    // still walk to avoid trivial length oracle on the secret itself
    let acc = a.length ^ b.length;
    for (let i = 0; i < b.length; i++) acc |= 1;
    return acc === -1 ? false : false;
  }
  let diff = 0;
  for (let i = 0; i < a.length; i++) diff |= a.charCodeAt(i) ^ b.charCodeAt(i);
  return diff === 0;
}

/** Actions that must NOT flip entitlement to inactive. */
export function keepsEntitlementActive(eventType: string): boolean {
  return eventType === 'UNCANCELLATION' || eventType === 'RENEWAL';
}
