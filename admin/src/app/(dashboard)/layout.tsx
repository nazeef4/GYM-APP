import Link from 'next/link';
import { redirect } from 'next/navigation';
import { getPrincipal } from '@/lib/supabaseAdmin';
import { can } from '@/lib/rbac';
import { SignOutButton } from './SignOutButton';

const NAV = [
  { href: '/dashboard', label: 'Overview', action: 'dashboard.view' as const },
  { href: '/users', label: 'Users', action: 'users.view' as const },
  { href: '/exercises', label: 'Exercises', action: 'exercises.view' as const },
  { href: '/muscles', label: 'Muscles & 3D', action: 'muscles.view' as const },
  { href: '/audit', label: 'Audit log', action: 'audit.view' as const },
];

/**
 * Server-side guard: no principal → login; suspended → blocked; nav items
 * filtered by role (least privilege — hidden actions are also denied by the
 * API layer, this is UX only).
 */
export default async function DashboardLayout({
  children,
}: {
  children: React.ReactNode;
}) {
  const principal = await getPrincipal();
  if (!principal) redirect('/login');
  if (principal.status === 'suspended') {
    return (
      <main className="flex min-h-screen items-center justify-center p-6">
        <div className="max-w-md rounded-xl border border-danger/40 bg-surface p-8 text-center">
          <h1 className="mb-2 text-lg font-semibold text-danger">Account suspended</h1>
          <p className="text-sm text-slate-400">
            Your admin access has been disabled. Contact the owner if you believe
            this is a mistake.
          </p>
        </div>
      </main>
    );
  }

  const items = NAV.filter((item) => can(principal, item.action));

  return (
    <div className="flex min-h-screen">
      <aside className="flex w-56 shrink-0 flex-col border-r border-slate-800 bg-surface p-4">
        <div className="mb-6 px-2">
          <div className="font-semibold text-brand">FlexAnatomy</div>
          <div className="text-xs uppercase tracking-wide text-slate-500">Admin</div>
        </div>
        <nav className="flex flex-1 flex-col gap-1">
          {items.map((item) => (
            <Link
              key={item.href}
              href={item.href}
              className="rounded-md px-3 py-2 text-sm text-slate-300 transition hover:bg-surfaceAlt hover:text-white"
            >
              {item.label}
            </Link>
          ))}
        </nav>
        <div className="border-t border-slate-800 pt-3">
          <div className="mb-2 px-3 text-xs text-slate-500">
            {principal.role.toUpperCase()} · {principal.userId.slice(0, 8)}…
          </div>
          <SignOutButton />
        </div>
      </aside>
      <main className="flex-1 overflow-x-auto p-8">{children}</main>
    </div>
  );
}
