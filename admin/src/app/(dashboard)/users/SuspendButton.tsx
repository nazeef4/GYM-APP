'use client';

import { useState, useTransition } from 'react';
import { useRouter } from 'next/navigation';

export function SuspendButton({ userId }: { userId: string }) {
  const router = useRouter();
  const [busy, startTransition] = useTransition();
  const [error, setError] = useState<string | null>(null);

  function suspend() {
    if (!confirm('Suspend this user? They will lose access immediately.')) return;
    startTransition(async () => {
      setError(null);
      const res = await fetch(`/api/users/${userId}/suspend`, { method: 'POST' });
      if (!res.ok) {
        const body = await res.json().catch(() => ({}));
        setError(body.error ?? 'Failed');
        return;
      }
      router.refresh();
    });
  }

  return (
    <span className="inline-flex items-center gap-2">
      {error && <span className="text-xs text-danger">{error}</span>}
      <button
        onClick={suspend}
        disabled={busy}
        className="rounded-md border border-danger/40 px-3 py-1 text-xs text-danger transition hover:bg-danger/10 disabled:opacity-50"
      >
        {busy ? '…' : 'Suspend'}
      </button>
    </span>
  );
}
