import { describe, expect, it } from 'vitest';
import {
  isValidEvent,
  normalize,
  keepsEntitlementActive,
  timingSafeEqual,
  type RcEvent,
} from '../../supabase/functions/_shared/revenuecat.ts';

const USER_UUID = '3f1a9c2e-1111-4222-8333-444455556666';
const FUTURE = String(Date.now() + 30 * 864e5);
const PAST = String(Date.now() - 864e5);

function event(overrides: Partial<RcEvent['event']> = {}): RcEvent {
  return {
    api_version: '1.0',
    event: {
      event_id: 'evt_1',
      type: 'INITIAL_PURCHASE',
      app_user_id: USER_UUID,
      product_id: 'premium_monthly',
      purchased_at_ms: Date.now(),
      expiration_at_ms: Number(FUTURE),
      store: 'APP_STORE',
      period_type: 'NORMAL',
      subscriber: {
        entitlements: { premium: { expires_date_ms: FUTURE } },
      },
      ...overrides,
    },
  };
}

describe('isValidEvent', () => {
  it('accepts a well-formed event', () => {
    expect(isValidEvent(event())).toBe(true);
  });

  it('rejects null / arrays / missing fields', () => {
    expect(isValidEvent(null)).toBe(false);
    expect(isValidEvent([])).toBe(false);
    expect(isValidEvent({})).toBe(false);
    expect(isValidEvent({ event: { type: 'X' } })).toBe(false);
    expect(isValidEvent({ event: { event_id: '', type: 'X', app_user_id: 'a' } })).toBe(false);
  });
});

describe('normalize', () => {
  it('initial purchase → active with future expiry', () => {
    const n = normalize(event())!;
    expect(n.active).toBe(true);
    expect(n.expiresAt).toBe(new Date(Number(FUTURE)).toISOString());
    expect(n.store).toBe('APP_STORE');
    expect(n.appUserId).toBe(USER_UUID);
  });

  it('renewal → active', () => {
    const n = normalize(event({ type: 'RENEWAL' }))!;
    expect(n.active).toBe(true);
  });

  it('expiration → inactive', () => {
    const n = normalize(event({ type: 'EXPIRATION', expiration_at_ms: Number(PAST) }))!;
    expect(n.active).toBe(false);
  });

  it('cancellation without expiry in the past stays active until expiry (grace)', () => {
    // Apple auto-renew off but period still valid
    const n = normalize(event({ type: 'CANCELLATION' }))!;
    expect(n.active).toBe(true, 'cancelled but not yet expired must stay active');
  });

  it('expiry in the past on any event → inactive', () => {
    const n = normalize(event({ type: 'CANCELLATION', expiration_at_ms: Number(PAST) }))!;
    expect(n.active).toBe(false);
  });

  it('rejects non-UUID app_user_id (anonymous RevenueCat ids)', () => {
    expect(normalize(event({ app_user_id: '$RCAnonymousID:abc' }))).toBeNull();
  });

  it('falls back to entitlement expiry when event lacks expiration_at_ms', () => {
    const e = event({ expiration_at_ms: undefined as unknown as number | null });
    const n = normalize(e)!;
    expect(n.active).toBe(true);
    expect(n.expiresAt).toBe(new Date(Number(FUTURE)).toISOString());
  });

  it('event_id preserved for idempotency', () => {
    expect(normalize(event({ event_id: 'evt_42' }))!.eventId).toBe('evt_42');
  });
});

describe('timingSafeEqual', () => {
  it('matches equal strings', () => {
    expect(timingSafeEqual('secret', 'secret')).toBe(true);
  });

  it('rejects different content of same length', () => {
    expect(timingSafeEqual('secreT', 'secret')).toBe(false);
  });

  it('rejects different lengths', () => {
    expect(timingSafeEqual('short', 'longer-value')).toBe(false);
  });

  it('rejects empty vs non-empty', () => {
    expect(timingSafeEqual('', 'x')).toBe(false);
  });
});

describe('keepsEntitlementActive', () => {
  it('renewal and uncancellation keep it', () => {
    expect(keepsEntitlementActive('RENEWAL')).toBe(true);
    expect(keepsEntitlementActive('UNCANCELLATION')).toBe(true);
    expect(keepsEntitlementActive('EXPIRATION')).toBe(false);
    expect(keepsEntitlementActive('CANCELLATION')).toBe(false);
  });
});
