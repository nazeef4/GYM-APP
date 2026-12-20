'use client';

import { FormEvent, useState } from 'react';
import { useRouter } from 'next/navigation';

interface ExerciseRow {
  id: string;
  slug: string;
  name: string;
  description: string;
  difficulty: string;
  category: string;
  status: string;
  is_premium: boolean;
  content_version: string;
  recommended_sets: number;
  recommended_reps: number;
  rest_seconds: number;
}

interface TutorialView {
  title: string;
  startingPosition: string;
  breathing: string;
  postureGuidance: string;
  commonMistakes: string;
  safetyNotes: string;
  beginnerModification: string;
  reviewStatus: string;
  reviewedBy: string;
  steps: string[];
}

export function ExerciseForm({
  exercise,
  readOnly,
  muscles,
  tutorial,
}: {
  exercise: ExerciseRow;
  readOnly: boolean;
  muscles: { role: string; name: string; slug: string }[];
  tutorial: TutorialView | null;
}) {
  const router = useRouter();
  const [name, setName] = useState(exercise.name);
  const [description, setDescription] = useState(exercise.description);
  const [difficulty, setDifficulty] = useState(exercise.difficulty);
  const [category, setCategory] = useState(exercise.category);
  const [status, setStatus] = useState(exercise.status);
  const [isPremium, setIsPremium] = useState(exercise.is_premium);
  const [busy, setBusy] = useState(false);
  const [message, setMessage] = useState<{ kind: 'ok' | 'err'; text: string } | null>(null);

  async function onSubmit(e: FormEvent) {
    e.preventDefault();
    setBusy(true);
    setMessage(null);
    try {
      const res = await fetch(`/api/exercises/${exercise.id}`, {
        method: 'PATCH',
        headers: { 'content-type': 'application/json' },
        body: JSON.stringify({
          name,
          description,
          difficulty,
          category,
          status,
          is_premium: isPremium,
        }),
      });
      const body = await res.json().catch(() => ({}));
      if (!res.ok) {
        setMessage({ kind: 'err', text: body.error ?? 'Update failed' });
        return;
      }
      setMessage({ kind: 'ok', text: 'Saved ✓' });
      router.refresh();
    } finally {
      setBusy(false);
    }
  }

  return (
    <div className="space-y-8">
      <form onSubmit={onSubmit} className="space-y-4 rounded-xl border border-slate-800 bg-surface p-6">
        {message && (
          <p
            className={`rounded-md px-3 py-2 text-sm ${
              message.kind === 'ok' ? 'bg-accent/15 text-accent' : 'bg-danger/15 text-danger'
            }`}
            role="status"
          >
            {message.text}
          </p>
        )}

        <div>
          <label className="mb-1 block text-sm text-slate-300">Name</label>
          <input
            value={name}
            onChange={(e) => setName(e.target.value)}
            disabled={readOnly}
            maxLength={120}
            className="w-full rounded-md bg-surfaceAlt px-3 py-2 disabled:opacity-60"
          />
        </div>

        <div>
          <label className="mb-1 block text-sm text-slate-300">Description</label>
          <textarea
            value={description}
            onChange={(e) => setDescription(e.target.value)}
            disabled={readOnly}
            rows={4}
            maxLength={5000}
            className="w-full rounded-md bg-surfaceAlt px-3 py-2 disabled:opacity-60"
          />
        </div>

        <div className="grid grid-cols-2 gap-4 md:grid-cols-4">
          <div>
            <label className="mb-1 block text-sm text-slate-300">Difficulty</label>
            <select
              value={difficulty}
              onChange={(e) => setDifficulty(e.target.value)}
              disabled={readOnly}
              className="w-full rounded-md bg-surfaceAlt px-3 py-2"
            >
              <option value="beginner">beginner</option>
              <option value="intermediate">intermediate</option>
              <option value="advanced">advanced</option>
            </select>
          </div>
          <div>
            <label className="mb-1 block text-sm text-slate-300">Category</label>
            <select
              value={category}
              onChange={(e) => setCategory(e.target.value)}
              disabled={readOnly}
              className="w-full rounded-md bg-surfaceAlt px-3 py-2"
            >
              {['strength', 'hypertrophy', 'endurance', 'flexibility', 'cardio', 'warmup'].map((c) => (
                <option key={c} value={c}>
                  {c}
                </option>
              ))}
            </select>
          </div>
          <div>
            <label className="mb-1 block text-sm text-slate-300">Status</label>
            <select
              value={status}
              onChange={(e) => setStatus(e.target.value)}
              disabled={readOnly}
              className="w-full rounded-md bg-surfaceAlt px-3 py-2"
            >
              {['draft', 'published', 'archived'].map((s) => (
                <option key={s} value={s}>
                  {s}
                </option>
              ))}
            </select>
          </div>
          <div className="flex items-end pb-2">
            <label className="flex items-center gap-2 text-sm text-slate-300">
              <input
                type="checkbox"
                checked={isPremium}
                onChange={(e) => setIsPremium(e.target.checked)}
                disabled={readOnly}
              />
              Premium
            </label>
          </div>
        </div>

        {!readOnly && (
          <button
            type="submit"
            disabled={busy}
            className="rounded-md bg-brand px-5 py-2 text-sm font-medium text-white hover:brightness-110 disabled:opacity-60"
          >
            {busy ? 'Saving…' : 'Save changes'}
          </button>
        )}
      </form>

      <section className="rounded-xl border border-slate-800 bg-surface p-6">
        <h2 className="mb-3 font-medium">Muscle mapping</h2>
        <div className="flex flex-wrap gap-2">
          {muscles.length === 0 && <span className="text-sm text-slate-500">No mappings.</span>}
          {muscles.map((m) => (
            <span
              key={`${m.slug}-${m.role}`}
              className={`rounded-full px-3 py-1 text-xs ${
                m.role === 'primary' ? 'bg-brand/20 text-brand' : 'bg-surfaceAlt text-slate-400'
              }`}
            >
              {m.name} · {m.role}
            </span>
          ))}
        </div>
      </section>

      {tutorial && (
        <section className="rounded-xl border border-slate-800 bg-surface p-6">
          <div className="mb-3 flex items-center justify-between">
            <h2 className="font-medium">Tutorial content</h2>
            <span
              className={`rounded px-2 py-0.5 text-xs ${
                tutorial.reviewStatus === 'approved'
                  ? 'bg-accent/15 text-accent'
                  : 'bg-warning/15 text-warning'
              }`}
            >
              {tutorial.reviewStatus}
              {tutorial.reviewedBy ? ` · ${tutorial.reviewedBy}` : ''}
            </span>
          </div>
          <dl className="space-y-2 text-sm">
            <div>
              <dt className="text-slate-500">Starting position</dt>
              <dd className="text-slate-300">{tutorial.startingPosition}</dd>
            </div>
            <div>
              <dt className="text-slate-500">Breathing</dt>
              <dd className="text-slate-300">{tutorial.breathing}</dd>
            </div>
            <div>
              <dt className="text-slate-500">Safety</dt>
              <dd className="text-slate-300">{tutorial.safetyNotes}</dd>
            </div>
            <div>
              <dt className="text-slate-500">Steps</dt>
              <dd className="list-inside list-decimal text-slate-300">
                {tutorial.steps.map((s, i) => (
                  <div key={i}>{s}</div>
                ))}
              </dd>
            </div>
            <div>
              <dt className="text-slate-500">Common mistakes</dt>
              <dd className="whitespace-pre-line text-slate-300">{tutorial.commonMistakes}</dd>
            </div>
          </dl>
          <p className="mt-3 text-xs text-slate-500">
            Content edits require qualified review before approval (content_versions
            tracks reviewer + date).
          </p>
        </section>
      )}
    </div>
  );
}
