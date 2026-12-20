/**
 * Server-side Supabase clients.
 *
 * - `adminClient`: service-role client used ONLY in server components / API
 *   route handlers. The key never ships to the browser (no NEXT_PUBLIC_).
 * - `browserClient`: anon-key client for authenticated user identity lookups.
 */
import { createClient, SupabaseClient } from '@supabase/supabase-js';
import { cookies } from 'next/headers';
import { createServerClient, type CookieOptions } from '@supabase/ssr';
import type { AdminPrincipal, AdminRole } from './rbac';

let cachedAdmin: SupabaseClient | null = null;

/** Service-role client (bypasses RLS — admin operations are audited). */
export function getAdminClient(): SupabaseClient {
  if (cachedAdmin) return cachedAdmin;
  const url = process.env.SUPABASE_URL ?? process.env.NEXT_PUBLIC_SUPABASE_URL;
  const key = process.env.SUPABASE_SERVICE_ROLE_KEY;
  if (!url || !key) {
    throw new Error(
      'Missing SUPABASE_URL / SUPABASE_SERVICE_ROLE_KEY — admin server cannot start.',
    );
  }
  cachedAdmin = createClient(url, key, {
    auth: { persistSession: false, autoRefreshToken: false },
  });
  return cachedAdmin;
}

/**
 * Resolve the signed-in user's admin principal (role + status) from
 * `admin_users`. Returns null for non-admins — the ONLY entry gate.
 */
function createAuthServerClient(): SupabaseClient {
  const url = process.env.NEXT_PUBLIC_SUPABASE_URL;
  const anon = process.env.NEXT_PUBLIC_SUPABASE_ANON_KEY;
  if (!url || !anon) throw new Error('Missing NEXT_PUBLIC_SUPABASE_* env vars');
  const cookieStore = cookies();
  return createServerClient(url, anon, {
    cookies: {
      get: (name: string) => cookieStore.get(name)?.value,
      set: (name: string, value: string, options: CookieOptions) => {
        try {
          cookieStore.set({ name, value, ...options });
        } catch {
          // refresh from a Server Component — safe to ignore
        }
      },
      remove: (name: string, options: CookieOptions) => {
        try {
          cookieStore.set({ name, value: '', ...options });
        } catch {
          // same as above
        }
      },
    },
  });
}

export async function getPrincipal(): Promise<AdminPrincipal | null> {
  try {
    const auth = createAuthServerClient();
    const {
      data: { user },
    } = await auth.auth.getUser();
    if (!user) return null;

    const admin = getAdminClient();
    const { data } = await admin
      .from('admin_users')
      .select('role, status')
      .eq('user_id', user.id)
      .maybeSingle();
    if (!data) return null;

    return {
      userId: user.id,
      role: data.role as AdminRole,
      status: data.status as 'active' | 'suspended',
    };
  } catch {
    return null;
  }
}

/** Append an audit row (best-effort; failures are logged, never silent). */
export async function audit(params: {
  principal: AdminPrincipal | null;
  action: string;
  targetType?: string;
  targetId?: string;
  metadata?: Record<string, unknown>;
  ip?: string;
}): Promise<void> {
  try {
    const admin = getAdminClient();
    const { error } = await admin.from('audit_logs').insert({
      admin_id: params.principal?.userId ?? null,
      action: params.action,
      target_type: params.targetType ?? null,
      target_id: params.targetId ?? null,
      metadata: params.metadata ?? {},
      ip: params.ip ?? null,
    });
    if (error) console.error('audit insert failed', error.message);
  } catch (e) {
    console.error('audit failure', e);
  }
}
