import { getAdminClient, getPrincipal } from '@/lib/supabaseAdmin';
import { can } from '@/lib/rbac';
import { SuspendButton } from './SuspendButton';

export const dynamic = 'force-dynamic';

export default async function UsersPage({ searchParams }: { searchParams?: { q?: string } }) {
  const principal = await getPrincipal();
  const admin = getAdminClient();
  const q = (searchParams?.q ?? '').trim();

  let query = admin
    .from('profiles')
    .select('id, display_name, email, created_at, deleted_at, subscriptions(status, store, expires_at)')
    .order('created_at', { ascending: false })
    .limit(100);
  if (q) query = query.or(`display_name.ilike.%${q}%,email.ilike.%${q}%`);

  const { data: users, error } = await query;
  const canSuspend = can(principal, 'users.suspend');

  return (
    <div>
      <h1 className="mb-6 text-2xl font-semibold">Users</h1>

      <form className="mb-6 flex gap-2" action="/users" method="get">
        <input
          name="q"
          defaultValue={q}
          placeholder="Search name or email…"
          className="w-80 rounded-md border border-slate-800 bg-surfaceAlt px-3 py-2 text-sm outline-none ring-brand focus:ring-1"
        />
        <button className="rounded-md bg-surfaceAlt px-4 py-2 text-sm hover:bg-slate-700">
          Search
        </button>
      </form>

      {error && (
        <p className="mb-4 text-sm text-danger">Failed to load users: {error.message}</p>
      )}

      <div className="overflow-hidden rounded-xl border border-slate-800">
        <table className="w-full text-sm">
          <thead className="bg-surfaceAlt text-left text-xs uppercase tracking-wide text-slate-500">
            <tr>
              <th className="px-4 py-3">User</th>
              <th className="px-4 py-3">Email</th>
              <th className="px-4 py-3">Joined</th>
              <th className="px-4 py-3">Subscription</th>
              <th className="px-4 py-3">Status</th>
              {canSuspend && <th className="px-4 py-3" />}
            </tr>
          </thead>
          <tbody>
            {(users ?? []).map((u) => {
              const sub = Array.isArray(u.subscriptions) ? u.subscriptions[0] : u.subscriptions;
              return (
                <tr key={u.id} className="border-t border-slate-800 bg-surface">
                  <td className="px-4 py-3 font-medium">{u.display_name}</td>
                  <td className="px-4 py-3 text-slate-400">{u.email}</td>
                  <td className="px-4 py-3 text-slate-400">
                    {new Date(u.created_at).toLocaleDateString()}
                  </td>
                  <td className="px-4 py-3">
                    {sub && sub.status === 'active' ? (
                      <span className="rounded bg-accent/15 px-2 py-0.5 text-xs text-accent">
                        {sub.store ?? 'active'}
                      </span>
                    ) : (
                      <span className="text-slate-500">free</span>
                    )}
                  </td>
                  <td className="px-4 py-3">
                    {u.deleted_at ? (
                      <span className="text-danger">deleted</span>
                    ) : (
                      <span className="text-slate-400">active</span>
                    )}
                  </td>
                  {canSuspend && (
                    <td className="px-4 py-3 text-right">
                      <SuspendButton userId={u.id} />
                    </td>
                  )}
                </tr>
              );
            })}
            {(users ?? []).length === 0 && (
              <tr>
                <td colSpan={6} className="px-4 py-8 text-center text-slate-500">
                  No users found.
                </td>
              </tr>
            )}
          </tbody>
        </table>
      </div>
    </div>
  );
}
