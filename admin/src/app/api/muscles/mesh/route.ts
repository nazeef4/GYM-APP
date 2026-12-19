import { NextRequest, NextResponse } from 'next/server';
import { authorize, AuthzError } from '@/lib/rbac';
import { audit, getAdminClient, getPrincipal } from '@/lib/supabaseAdmin';
import { validateMeshMapping, ValidationError } from '@/lib/validation';

export const dynamic = 'force-dynamic';

/** POST /api/muscles/mesh — map a muscle to a GLB mesh node (editor+). */
export async function POST(req: NextRequest) {
  const principal = await getPrincipal();
  try {
    const body = await req.json();
    const mapping = validateMeshMapping(body);

    // muscle must exist
    const admin = getAdminClient();
    const { data: muscle } = await admin
      .from('muscles')
      .select('id')
      .eq('slug', mapping.muscleId)
      .maybeSingle();
    if (!muscle) {
      return NextResponse.json({ error: 'Unknown muscle' }, { status: 404 });
    }

    authorize(principal, 'muscles.edit');

    const { error } = await admin.from('muscle_mesh_mappings').upsert(
      {
        muscle_id: muscle.id,
        asset_key: mapping.assetKey,
        mesh_name: mapping.meshName,
      },
      { onConflict: 'asset_key,mesh_name' },
    );
    if (error) {
      return NextResponse.json({ error: error.message }, { status: 400 });
    }

    await audit({
      principal,
      action: 'muscle.mesh.map',
      targetType: 'muscle',
      targetId: muscle.id,
      metadata: { meshName: mapping.meshName, assetKey: mapping.assetKey },
      ip: req.headers.get('x-forwarded-for')?.split(',')[0]?.trim(),
    });

    return NextResponse.json({ ok: true });
  } catch (e) {
    if (e instanceof AuthzError) {
      return NextResponse.json({ error: e.message }, { status: e.status });
    }
    if (e instanceof ValidationError) {
      return NextResponse.json({ error: e.message }, { status: 422 });
    }
    return NextResponse.json({ error: 'Unexpected error' }, { status: 500 });
  }
}
