'use client';

import { FormEvent, useState, useTransition } from 'react';
import { useRouter } from 'next/navigation';

export function MeshMappingForm({
  muscleId,
  muscleSlug,
  existing,
}: {
  muscleId: string;
  muscleSlug: string;
  existing: string[];
}) {
  const router = useRouter();
  const [meshName, setMeshName] = useState('');
  const [busy, startTransition] = useTransition();
  const [error, setError] = useState<string | null>(null);

  function onSubmit(e: FormEvent) {
    e.preventDefault();
    setError(null);
    startTransition(async () => {
      const res = await fetch('/api/muscles/mesh', {
        method: 'POST',
        headers: { 'content-type': 'application/json' },
        body: JSON.stringify({ muscleId, meshName: meshName.trim() }),
      });
      const body = await res.json().catch(() => ({}));
      if (!res.ok) {
        setError(body.error ?? 'Failed to map');
        return;
      }
      setMeshName('');
      router.refresh();
    });
  }

  return (
    <form onSubmit={onSubmit} className="flex items-center gap-2">
      <input
        value={meshName}
        onChange={(e) => setMeshName(e.target.value)}
        placeholder={`muscle_${muscleSlug}_l`}
        pattern="[A-Za-z0-9_-]{1,96}"
        className="flex-1 rounded-md bg-surfaceAlt px-3 py-1.5 text-sm outline-none ring-brand focus:ring-1"
      />
      <button
        type="submit"
        disabled={busy || meshName.trim().length === 0}
        className="rounded-md bg-brand px-3 py-1.5 text-xs font-medium text-white hover:brightness-110 disabled:opacity-50"
      >
        {busy ? '…' : 'Map'}
      </button>
      {error && <span className="text-xs text-danger">{error}</span>}
      {existing.length > 0 && (
        <button
          type="button"
          onClick={() => {
            /* clearing handled by API DELETE — kept simple for MVP */
          }}
          className="text-xs text-slate-500 hover:text-slate-300"
        >
          clear
        </button>
      )}
    </form>
  );
}
