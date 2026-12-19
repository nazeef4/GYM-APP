/**
 * Input validation for admin mutations (server-side, before any DB write).
 * Mirrors the DB constraints — defense in depth (OWASP ASVS V5).
 */

export interface ExercisePatch {
  name?: string;
  description?: string;
  difficulty?: 'beginner' | 'intermediate' | 'advanced';
  category?: 'strength' | 'hypertrophy' | 'endurance' | 'flexibility' | 'cardio' | 'warmup';
  status?: 'draft' | 'published' | 'archived';
  is_premium?: boolean;
}

export class ValidationError extends Error {
  constructor(message: string) {
    super(message);
    this.name = 'ValidationError';
  }
}

const SLUG_RE = /^[a-z0-9_-]{1,80}$/;
const MAX_TEXT = 5000;

/** Validate a partial exercise update; throws [ValidationError] on bad input. */
export function validateExercisePatch(input: unknown): ExercisePatch {
  if (typeof input !== 'object' || input === null || Array.isArray(input)) {
    throw new ValidationError('Payload must be an object');
  }
  const raw = input as Record<string, unknown>;
  const out: ExercisePatch = {};

  if (raw.name !== undefined) {
    if (typeof raw.name !== 'string' || raw.name.trim().length < 2 || raw.name.length > 120) {
      throw new ValidationError('name must be 2–120 characters');
    }
    out.name = raw.name.trim();
  }
  if (raw.description !== undefined) {
    if (typeof raw.description !== 'string' || raw.description.length > MAX_TEXT) {
      throw new ValidationError(`description must be ≤ ${MAX_TEXT} characters`);
    }
    out.description = raw.description;
  }
  if (raw.difficulty !== undefined) {
    if (!['beginner', 'intermediate', 'advanced'].includes(raw.difficulty as string)) {
      throw new ValidationError('invalid difficulty');
    }
    out.difficulty = raw.difficulty as ExercisePatch['difficulty'];
  }
  if (raw.category !== undefined) {
    const allowed = ['strength', 'hypertrophy', 'endurance', 'flexibility', 'cardio', 'warmup'];
    if (!allowed.includes(raw.category as string)) {
      throw new ValidationError('invalid category');
    }
    out.category = raw.category as ExercisePatch['category'];
  }
  if (raw.status !== undefined) {
    if (!['draft', 'published', 'archived'].includes(raw.status as string)) {
      throw new ValidationError('invalid status');
    }
    out.status = raw.status as ExercisePatch['status'];
  }
  if (raw.is_premium !== undefined) {
    if (typeof raw.is_premium !== 'boolean') throw new ValidationError('is_premium must be boolean');
    out.is_premium = raw.is_premium;
  }

  return out;
}

/** Validate a muscle→mesh mapping edit. */
export function validateMeshMapping(input: unknown): {
  muscleId: string;
  meshName: string;
  assetKey: string;
} {
  if (typeof input !== 'object' || input === null) {
    throw new ValidationError('Payload must be an object');
  }
  const raw = input as Record<string, unknown>;
  const muscleId = raw.muscleId;
  const meshName = raw.meshName;
  const assetKey = raw.assetKey ?? 'anatomy_v1';

  if (typeof muscleId !== 'string' || !SLUG_RE.test(muscleId)) {
    throw new ValidationError('invalid muscleId');
  }
  if (typeof meshName !== 'string' || !/^[A-Za-z0-9_-]{1,96}$/.test(meshName)) {
    throw new ValidationError('invalid meshName');
  }
  if (typeof assetKey !== 'string' || !SLUG_RE.test(assetKey)) {
    throw new ValidationError('invalid assetKey');
  }
  return { muscleId, meshName, assetKey };
}

/** Never log or echo secrets from client payloads. */
export function redactSensitive(payload: Record<string, unknown>): Record<string, unknown> {
  const forbidden = ['password', 'token', 'secret', 'service_role', 'api_key', 'authorization'];
  const out: Record<string, unknown> = {};
  for (const [k, v] of Object.entries(payload)) {
    out[k] = forbidden.some((f) => k.toLowerCase().includes(f)) ? '[redacted]' : v;
  }
  return out;
}
