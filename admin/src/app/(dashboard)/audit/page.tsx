import { getAdminClient } from '@/lib/supabaseAdmin';

export const dynamic = 'force-dynamic';

export default async function AuditPage({ searchParams }: { searchParams?: { action?: string } }) {
  const admin = getAdminClient();
  const action = (searchParams?.action ?? '').trim();

  let query = admin
    .from('audit_logs')
    .select('id, action, target_type, target_id, metadata, created_at, admin_users(role)')
    .order('created_at', { ascending: false })
    .limit(200);
  if (action) query = query.ilike('action', `%${action}%`);

  const { data: logs, error } = await query;

  return (
    <div>
      <h1 className="mb-6 text-2xl font-semibold">Audit log</h1>

      <form className="mb-6 flex gap-2" action="/audit" method="get">
        <input
          name="action"
          defaultValue={action}
          placeholder="Filter by action, e.g. exercise.update"
          className="w-96 rounded-md border border-slate-800 bg-surfaceAlt px-3 py-2 text-sm outline-none ring-brand focus:ring-1"
        />
        <button className="rounded-md bg-surfaceAlt px-4 py-2 text-sm hover:bg-slate-700">
          Filter
        </button>
      </form>

      {error && <p className="mb-4 text-sm text-danger">{error.message}</p>}

      <div className="overflow-hidden rounded-xl border border-slate-800">
        <table className="w-full text-sm">
          <thead className="bg-surfaceAlt text-left text-xs uppercase tracking-wide text-slate-500">
            <tr>
              <th className="px-4 py-3">When</th>
              <th className="px-4 py-3">Action</th>
              <th className="px-4 py-3">Actor</th>
              <th className="px-4 py-3">Target</th>
              <th className="px-4 py-3">Metadata</th>
            </tr>
          </thead>
          <tbody>
            {(logs ?? []).map((log) => (
              <tr key={log.id} className="border-t border-slate-800 bg-surface">
                <td className="px-4 py-3 text-slate-400">
                  {new Date(log.created_at).toLocaleString()}
                </td>
                <td className="px-4 py-3 font-mono text-xs text-brand">{log.action}</td>
                <td className="px-4 py-3 text-slate-400">
                  {(log.admin_users as unknown as { role?: string })?.role ?? 'system'}
                </td>
                <td className="px-4 py-3 text-slate-400">
                  {log.target_type ?? '—'}
                  {log.target_id ? ` · ${String(log.target_id).slice(0, 8)}…` : ''}
                </td>
                <td className="max-w-xs truncate px-4 py-3 font-mono text-xs text-slate-500">
                  {JSON.stringify(log.metadata)}
                </td>
              </tr>
            ))}
            {(logs ?? []).length === 0 && (
              <tr>
                <td colSpan={5} className="px-4 py-8 text-center text-slate-500">
                  No audit entries yet.
                </td>
              </tr>
            )}
          </tbody>
        </table>
      </div>
    </div>
  );
}
