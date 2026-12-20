import { notFound } from 'next/navigation';
import { getAdminClient, getPrincipal } from '@/lib/supabaseAdmin';
import { can } from '@/lib/rbac';
import { ExerciseForm } from './ExerciseForm';

export const dynamic = 'force-dynamic';

export default async function ExerciseEditPage({
  params,
}: {
  params: { id: string };
}) {
  const principal = await getPrincipal();
  const canEdit = can(principal, 'exercises.edit');
  const admin = getAdminClient();

  const { data: exercise } = await admin
    .from('exercises')
    .select(
      'id, slug, name, description, difficulty, category, status, is_premium, content_version, recommended_sets, recommended_reps, rest_seconds',
    )
    .eq('id', params.id)
    .maybeSingle();

  if (!exercise) notFound();

  const { data: muscles } = await admin
    .from('exercise_muscles')
    .select('role, side, muscles(id, name, slug)')
    .eq('exercise_id', params.id);

  const { data: tutorial } = await admin
    .from('exercise_tutorials')
    .select('id, title, starting_position, breathing, posture_guidance, common_mistakes, safety_notes, beginner_modification, review_status, reviewed_by, exercise_steps(step_number, instruction)')
    .eq('exercise_id', params.id)
    .maybeSingle();

  return (
    <div className="max-w-3xl">
      <h1 className="mb-1 text-2xl font-semibold">{exercise.name}</h1>
      <p className="mb-6 text-sm text-slate-400">
        {exercise.slug} · v{exercise.content_version} ·{' '}
        {!canEdit && <span className="text-warning">read-only (viewer role)</span>}
      </p>

      <ExerciseForm
        exercise={exercise}
        readOnly={!canEdit}
        muscles={(muscles ?? []).map((m) => {
          const muscle = Array.isArray(m.muscles) ? m.muscles[0] : m.muscles;
          return {
            role: m.role,
            name: muscle?.name ?? '',
            slug: muscle?.slug ?? '',
          };
        })}
        tutorial={
          tutorial
            ? {
                title: tutorial.title,
                startingPosition: tutorial.starting_position,
                breathing: tutorial.breathing,
                postureGuidance: tutorial.posture_guidance ?? '',
                commonMistakes: Array.isArray(tutorial.common_mistakes)
                  ? (tutorial.common_mistakes as string[]).join('\n')
                  : '',
                safetyNotes: tutorial.safety_notes,
                beginnerModification: tutorial.beginner_modification ?? '',
                reviewStatus: tutorial.review_status,
                reviewedBy: tutorial.reviewed_by ?? '',
                steps: (tutorial.exercise_steps ?? [])
                  .sort((a, b) => a.step_number - b.step_number)
                  .map((s) => s.instruction),
              }
            : null
        }
      />
    </div>
  );
}
