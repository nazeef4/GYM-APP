/**
 * Browser-safe Supabase client (anon key) for client components.
 * No server-only imports — safe to bundle into the client runtime.
 */
import { createBrowserClient } from '@supabase/ssr';

export function getBrowserClient() {
  const url = process.env.NEXT_PUBLIC_SUPABASE_URL;
  const anon = process.env.NEXT_PUBLIC_SUPABASE_ANON_KEY;
  if (!url || !anon) throw new Error('Missing NEXT_PUBLIC_SUPABASE_* env vars');
  return createBrowserClient(url, anon);
}
