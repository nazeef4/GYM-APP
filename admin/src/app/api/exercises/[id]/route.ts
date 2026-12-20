import { NextRequest, NextResponse } from 'next/server';
import { authorize, AuthzError } from '@/lib/rbac';
import { audit, getAdminClient, getPrincipal } from '@/lib/supabaseAdmin';
import { redactSensitive, validateExercisePatch, ValidationError } from '@/lib/validation';

export const dynamic = 'force-dynamic';

/**
 * PATCH /api/exercises/:id — server-side RBAC + validation + audit.
 * Publish/unpublish requires `exercises.publish`; content edits require
 * `exercises.edit`. Viewer role is always rejected for mutations.
 */
export async function PATCH(
  req: NextRequest,
  { params }: { params: { id: string } },
) {
  const principal = await getPrincipal();
  try {
    const body = await req.json();
    const patch = validateExercisePatch(body);

    // publishing is a separate, higher-privilege action
    if (patch.status !== undefined) {
      authorize(principal, 'exercises.publish');
    }
    if (Object.keys(patch).some((k) => k !== 'status')) {
      authorize(principal, 'exercises.edit');
    }
    authorize(principal, 'exercises.view');

    const admin = getAdminClient();
    const { data, error } = await admin
      .from('exercises')
      .update(patch)
      .eq('id', params.id)
      .is('deleted_at', null)
      .select('id, name, status, content_version')
      .single();

    if (error) {
      return NextResponse.json({ error: error.message }, { status: 400 });
    }

    // bump content version on content edits (content_versions audit trail)
    if (patch.name !== undefined || patch.description !== undefined) {
      const parts = (data.content_version ?? '1.0.0').split('.').map(Number);
      const next = `${parts[0] ?? 1}.${(parts[1] ?? 0) + 1}.0`;
      await admin.from('exercises').update({ content_version: next }).eq('id', params.id);
      await admin.from('content_versions').insert({
        entity_type: 'exercise',
        entity_id: params.id,
        version: next,
        change_summary: 'Admin edit',
        created_by: principal?.userId ?? null,
      });
    }

    await audit({
      principal,
      action: 'exercise.update',
      targetType: 'exercise',
      targetId: params.id,
      metadata: redactSensitive(patch as Record<string, unknown>),
      ip: req.headers.get('x-forwarded-for')?.split(',')[0]?.trim(),
    });

    return NextResponse.json({ ok: true, exercise: data });
  } catch (e) {
    if (e instanceof AuthzError) {
      await audit({
        principal,
        action: 'exercise.update.denied',
        targetType: 'exercise',
        targetId: params.id,
        metadata: { reason: e.message },
      });
      return NextResponse.json({ error: e.message }, { status: e.status });
    }
    if (e instanceof ValidationError) {
      return NextResponse.json({ error: e.message }, { status: 422 });
    }
    return NextResponse.json({ error: 'Unexpected error' }, { status: 500 });
  }
}
