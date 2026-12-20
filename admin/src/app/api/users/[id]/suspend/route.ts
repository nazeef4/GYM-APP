import { NextRequest, NextResponse } from 'next/server';
import { authorize, AuthzError } from '@/lib/rbac';
import { audit, getAdminClient, getPrincipal } from '@/lib/supabaseAdmin';

export const dynamic = 'force-dynamic';

/**
 * POST /api/users/:id/suspend — owner-only (users.suspend), fully audited.
 * Suspension flips admin status for admin accounts and soft-deletes the
 * end-user profile (revoking RLS access immediately).
 */
export async function POST(
  req: NextRequest,
  { params }: { params: { id: string } },
) {
  const principal = await getPrincipal();
  try {
    authorize(principal, 'users.suspend');

    const admin = getAdminClient();

    // never allow suspending yourself (lockout protection)
    if (principal!.userId === params.id) {
      return NextResponse.json({ error: 'You cannot suspend yourself.' }, { status: 400 });
    }

    const { data, error } = await admin
      .from('profiles')
      .update({ deleted_at: new Date().toISOString() })
      .eq('id', params.id)
      .is('deleted_at', null)
      .select('id')
      .single();

    if (error || !data) {
      return NextResponse.json({ error: 'User not found or already suspended.' }, { status: 404 });
    }

    // also disable any admin role they hold
    await admin
      .from('admin_users')
      .update({ status: 'suspended' })
      .eq('user_id', params.id);

    await audit({
      principal,
      action: 'user.suspend',
      targetType: 'profile',
      targetId: params.id,
      metadata: {},
      ip: req.headers.get('x-forwarded-for')?.split(',')[0]?.trim(),
    });

    return NextResponse.json({ ok: true });
  } catch (e) {
    if (e instanceof AuthzError) {
      await audit({
        principal,
        action: 'user.suspend.denied',
        targetType: 'profile',
        targetId: params.id,
        metadata: { reason: e.message },
      });
      return NextResponse.json({ error: e.message }, { status: e.status });
    }
    return NextResponse.json({ error: 'Unexpected error' }, { status: 500 });
  }
}
