import { getAdminClient, getPrincipal } from '@/lib/supabaseAdmin';
import { can } from '@/lib/rbac';
import { MeshMappingForm } from './MeshMappingForm';

export const dynamic = 'force-dynamic';

export default async function MusclesPage() {
  const principal = await getPrincipal();
  const canEdit = can(principal, 'muscles.edit');
  const admin = getAdminClient();

  const [{ data: muscles }, { data: mappings }] = await Promise.all([
    admin
      .from('muscles')
      .select('id, slug, name, side, description, muscle_groups(name, slug, body_regions(name))')
      .order('sort_order'),
    admin.from('muscle_mesh_mappings').select('muscle_id, mesh_name, asset_key'),
  ]);

  const mappingByMuscle = new Map<string, string[]>();
  for (const m of mappings ?? []) {
    const list = mappingByMuscle.get(m.muscle_id) ?? [];
    list.push(m.mesh_name);
    mappingByMuscle.set(m.muscle_id, list);
  }

  return (
    <div>
      <h1 className="mb-1 text-2xl font-semibold">Muscles &amp; 3D mappings</h1>
      <p className="mb-6 max-w-2xl text-sm text-slate-400">
        Mesh names must match node names inside the GLB anatomy model
        (<code className="text-brand">muscle_&lt;slug&gt;[_l|_r]</code>). The 3D
        explorer resolves taps through this table — keep it in sync with the
        asset pipeline.
      </p>

      <div className="grid gap-4 lg:grid-cols-2">
        {(muscles ?? []).map((muscle) => {
          const meshes = mappingByMuscle.get(muscle.id) ?? [];
          return (
            <div
              key={muscle.id}
              className="rounded-xl border border-slate-800 bg-surface p-4"
            >
              <div className="mb-1 flex items-center justify-between">
                <div>
                  <span className="font-medium">{muscle.name}</span>
                  <span className="ml-2 text-xs text-slate-500">{muscle.slug}</span>
                </div>
                <span className="rounded bg-surfaceAlt px-2 py-0.5 text-xs text-slate-400">
                  {muscle.side}
                </span>
              </div>
              <div className="mb-2 text-xs text-slate-500">
                {(muscle.muscle_groups as unknown as { name?: string })?.name ?? '—'} ·{' '}
                {(muscle.muscle_groups as unknown as { body_regions?: { name?: string } })?.body_regions
                  ?.name ?? '—'}
              </div>
              <p className="mb-3 line-clamp-2 text-sm text-slate-400">{muscle.description}</p>
              <div className="flex flex-wrap gap-1.5">
                {meshes.length === 0 && (
                  <span className="text-xs text-warning">No mesh mapped — 3D tap disabled</span>
                )}
                {meshes.map((mesh) => (
                  <code
                    key={mesh}
                    className="rounded bg-surfaceAlt px-2 py-0.5 text-xs text-accent"
                  >
                    {mesh}
                  </code>
                ))}
              </div>
              {canEdit && (
                <div className="mt-3 border-t border-slate-800 pt-3">
                  <MeshMappingForm
                    muscleId={muscle.id}
                    muscleSlug={muscle.slug}
                    existing={meshes}
                  />
                </div>
              )}
            </div>
          );
        })}
      </div>
    </div>
  );
}
