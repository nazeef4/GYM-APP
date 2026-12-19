import { getAdminClient, getPrincipal } from '@/lib/supabaseAdmin';
import { can } from '@/lib/rbac';

export const dynamic = 'force-dynamic';

async function stat(label: string, value: number | string, hint?: string) {
  return { label, value, hint };
}

export default async function DashboardPage() {
  const principal = await getPrincipal();
  const admin = getAdminClient();

  const [
    profiles,
    activeSubs,
    publishedExercises,
    sessions7d,
    newUsers7d,
    premiumCount,
  ] = await Promise.all([
    admin.from('profiles').select('id', { count: 'exact', head: true }),
    admin
      .from('user_entitlements')
      .select('id', { count: 'exact', head: true })
      .eq('entitlement', 'premium')
      .eq('active', true),
    admin
      .from('exercises')
      .select('id', { count: 'exact', head: true })
      .eq('status', 'published')
      .is('deleted_at', null),
    admin
      .from('workout_sessions')
      .select('id', { count: 'exact', head: true })
      .gte('started_at', new Date(Date.now() - 7 * 864e5).toISOString()),
    admin
      .from('profiles')
      .select('id', { count: 'exact', head: true })
      .gte('created_at', new Date(Date.now() - 7 * 864e5).toISOString()),
    admin
      .from('subscriptions')
      .select('id', { count: 'exact', head: true })
      .eq('status', 'active'),
  ]);

  const cards = [
    await stat('Total users', profiles.count ?? 0),
    await stat('New users (7d)', newUsers7d.count ?? 0),
    await stat('Workouts (7d)', sessions7d.count ?? 0),
    await stat('Published exercises', publishedExercises.count ?? 0),
    await stat('Premium entitlements', activeSubs.count ?? '—'),
    await stat('Active subscriptions', premiumCount.count ?? '—'),
  ];

  return (
    <div>
      <h1 className="mb-1 text-2xl font-semibold">Overview</h1>
      <p className="mb-8 text-sm text-slate-400">
        Signed in as <span className="text-slate-200">{principal?.role}</span>. Metrics
        refresh on each load.
      </p>

      <div className="grid grid-cols-2 gap-4 lg:grid-cols-3 xl:grid-cols-6">
        {cards.map((card) => (
          <div
            key={card.label}
            className="rounded-xl border border-slate-800 bg-surface p-4"
          >
            <div className="text-2xl font-semibold text-brand">{card.value}</div>
            <div className="mt-1 text-xs text-slate-400">{card.label}</div>
          </div>
        ))}
      </div>

      <section className="mt-10">
        <h2 className="mb-3 text-lg font-medium">Quick actions</h2>
        <div className="flex flex-wrap gap-3">
          <ActionLink href="/exercises" show={can(principal, 'exercises.view')}>
            Manage exercises
          </ActionLink>
          <ActionLink href="/users" show={can(principal, 'users.view')}>
            Review users
          </ActionLink>
          <ActionLink href="/muscles" show={can(principal, 'muscles.view')}>
            Edit 3D muscle mappings
          </ActionLink>
        </div>
      </section>
    </div>
  );
}

function ActionLink({
  href,
  show,
  children,
}: {
  href: string;
  show: boolean;
  children: React.ReactNode;
}) {
  if (!show) return null;
  return (
    <a
      href={href}
      className="rounded-md border border-slate-700 bg-surfaceAlt px-4 py-2 text-sm transition hover:border-brand"
    >
      {children}
    </a>
  );
}
