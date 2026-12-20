'use client';

import { FormEvent, useState } from 'react';
import { useRouter } from 'next/navigation';
import { getBrowserClient } from '@/lib/supabaseBrowser';

export default function LoginPage() {
  const router = useRouter();
  const [email, setEmail] = useState('');
  const [password, setPassword] = useState('');
  const [error, setError] = useState<string | null>(null);
  const [busy, setBusy] = useState(false);

  async function onSubmit(e: FormEvent) {
    e.preventDefault();
    setError(null);
    setBusy(true);
    try {
      const supabase = getBrowserClient();
      const { error: signInError } = await supabase.auth.signInWithPassword({
        email: email.trim(),
        password,
      });
      if (signInError) {
        setError('Invalid credentials.');
        return;
      }
      // role check happens server-side on the dashboard layout
      router.push('/dashboard');
      router.refresh();
    } catch {
      setError('Sign in failed. Try again.');
    } finally {
      setBusy(false);
    }
  }

  return (
    <main className="flex min-h-screen items-center justify-center p-4">
      <form
        onSubmit={onSubmit}
        className="w-full max-w-sm rounded-xl border border-slate-800 bg-surface p-8"
      >
        <h1 className="mb-1 text-xl font-semibold">FlexAnatomy Admin</h1>
        <p className="mb-6 text-sm text-slate-400">
          Restricted console — all actions are RBAC-checked and audited.
        </p>
        {error && (
          <p className="mb-4 rounded-md bg-danger/15 px-3 py-2 text-sm text-danger" role="alert">
            {error}
          </p>
        )}
        <label className="mb-1 block text-sm text-slate-300" htmlFor="email">
          Email
        </label>
        <input
          id="email"
          type="email"
          required
          autoComplete="username"
          value={email}
          onChange={(e) => setEmail(e.target.value)}
          className="mb-4 w-full rounded-md bg-surfaceAlt px-3 py-2 outline-none ring-brand focus:ring-1"
        />
        <label className="mb-1 block text-sm text-slate-300" htmlFor="password">
          Password
        </label>
        <input
          id="password"
          type="password"
          required
          autoComplete="current-password"
          value={password}
          onChange={(e) => setPassword(e.target.value)}
          className="mb-6 w-full rounded-md bg-surfaceAlt px-3 py-2 outline-none ring-brand focus:ring-1"
        />
        <button
          type="submit"
          disabled={busy}
          className="w-full rounded-md bg-brand px-4 py-2 font-medium text-white transition hover:brightness-110 disabled:opacity-60"
        >
          {busy ? 'Signing in…' : 'Sign in'}
        </button>
        <p className="mt-4 text-center text-xs text-slate-500">
          MFA required for owner accounts (enforced via authenticator app).
        </p>
      </form>
    </main>
  );
}
