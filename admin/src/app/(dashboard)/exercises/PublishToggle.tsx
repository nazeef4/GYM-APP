'use client';

import { useTransition } from 'react';
import { useRouter } from 'next/navigation';

export function PublishToggle({
  exerciseId,
  status,
  disabled,
}: {
  exerciseId: string;
  status: string;
  disabled: boolean;
}) {
  const router = useRouter();
  const [busy, startTransition] = useTransition();

  function toggle() {
    const next = status === 'published' ? 'draft' : 'published';
    startTransition(async () => {
      const res = await fetch(`/api/exercises/${exerciseId}`, {
        method: 'PATCH',
        headers: { 'content-type': 'application/json' },
        body: JSON.stringify({ status: next }),
      });
      if (res.ok) router.refresh();
    });
  }

  if (disabled) {
    return (
      <span className="rounded px-2 py-0.5 text-xs text-slate-500">{status}</span>
    );
  }

  return (
    <button
      onClick={toggle}
      disabled={busy}
      className={`rounded px-2 py-0.5 text-xs font-medium transition disabled:opacity-50 ${
        status === 'published'
          ? 'bg-accent/15 text-accent hover:bg-accent/25'
          : 'bg-surfaceAlt text-slate-400 hover:text-slate-200'
      }`}
    >
      {busy ? '…' : status}
    </button>
  );
}
