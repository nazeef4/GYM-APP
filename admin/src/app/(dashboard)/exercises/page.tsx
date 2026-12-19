import Link from 'next/link';
import { getAdminClient } from '@/lib/supabaseAdmin';
import { getPrincipal } from '@/lib/supabaseAdmin';
import { can } from '@/lib/rbac';
import { PublishToggle } from './PublishToggle';

export const dynamic = 'force-dynamic';

export default async function ExercisesPage() {
  const principal = await getPrincipal();
  const admin = getAdminClient();
  const canEdit = can(principal, 'exercises.edit');
  const canPublish = can(principal, 'exercises.publish');

  const { data: exercises, error } = await admin
    .from('exercises')
    .select(
      'id, slug, name, difficulty, category, status, is_premium, content_version, updated_at, exercise_muscles(role, muscles(name))',
    )
    .is('deleted_at', null)
    .order('updated_at', { ascending: false })
    .limit(200);

  return (
    <div>
      <div className="mb-6 flex items-center justify-between">
        <h1 className="text-2xl font-semibold">Exercises</h1>
        {canEdit && (
          <Link
            href="/exercises/new"
            className="rounded-md bg-brand px-4 py-2 text-sm font-medium text-white hover:brightness-110"
          >
            New exercise
          </Link>
        )}
      </div>

      {error && <p className="mb-4 text-sm text-danger">{error.message}</p>}

      <div className="overflow-hidden rounded-xl border border-slate-800">
        <table className="w-full text-sm">
          <thead className="bg-surfaceAlt text-left text-xs uppercase tracking-wide text-slate-500">
            <tr>
              <th className="px-4 py-3">Name</th>
              <th className="px-4 py-3">Difficulty</th>
              <th className="px-4 py-3">Category</th>
              <th className="px-4 py-3">Primary muscles</th>
              <th className="px-4 py-3">Version</th>
              <th className="px-4 py-3">Status</th>
            </tr>
          </thead>
          <tbody>
            {(exercises ?? []).map((ex) => {
              const primaries = (ex.exercise_muscles ?? [])
                .filter((m) => m.role === 'primary')
                .map((m) => {
                  const muscle = Array.isArray(m.muscles) ? m.muscles[0] : m.muscles;
                  return muscle?.name as string | undefined;
                })
                .filter(Boolean)
                .slice(0, 3);
              return (
                <tr key={ex.id} className="border-t border-slate-800 bg-surface">
                  <td className="px-4 py-3">
                    {canEdit ? (
                      <Link href={`/exercises/${ex.id}`} className="font-medium text-brand hover:underline">
                        {ex.name}
                      </Link>
                    ) : (
                      <span className="font-medium">{ex.name}</span>
                    )}
                    <div className="text-xs text-slate-500">{ex.slug}</div>
                  </td>
                  <td className="px-4 py-3 text-slate-400">{ex.difficulty}</td>
                  <td className="px-4 py-3 text-slate-400">{ex.category}</td>
                  <td className="px-4 py-3 text-slate-400">{primaries.join(', ') || '—'}</td>
                  <td className="px-4 py-3 text-slate-400">{ex.content_version}</td>
                  <td className="px-4 py-3">
                    <PublishToggle
                      exerciseId={ex.id}
                      status={ex.status}
                      disabled={!canPublish}
                    />
                    {ex.is_premium && (
                      <span className="ml-2 rounded bg-warning/15 px-2 py-0.5 text-xs text-warning">
                        PRO
                      </span>
                    )}
                  </td>
                </tr>
              );
            })}
            {(exercises ?? []).length === 0 && (
              <tr>
                <td colSpan={6} className="px-4 py-8 text-center text-slate-500">
                  No exercises yet — run the seed.
                </td>
              </tr>
            )}
          </tbody>
        </table>
      </div>
    </div>
  );
}
