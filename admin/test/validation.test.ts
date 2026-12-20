import { describe, expect, it } from 'vitest';
import {
  redactSensitive,
  validateExercisePatch,
  validateMeshMapping,
  ValidationError,
} from '../src/lib/validation';

describe('validateExercisePatch', () => {
  it('accepts a valid partial patch', () => {
    const patch = validateExercisePatch({
      name: 'Incline Press',
      difficulty: 'intermediate',
      status: 'published',
      is_premium: false,
    });
    expect(patch.name).toBe('Incline Press');
    expect(patch.difficulty).toBe('intermediate');
    expect(patch.status).toBe('published');
  });

  it('rejects non-objects', () => {
    expect(() => validateExercisePatch(null)).toThrow(ValidationError);
    expect(() => validateExercisePatch([])).toThrow(ValidationError);
    expect(() => validateExercisePatch('x')).toThrow(ValidationError);
  });

  it('rejects bad difficulty / category / status enums', () => {
    expect(() => validateExercisePatch({ difficulty: 'godlike' })).toThrow(ValidationError);
    expect(() => validateExercisePatch({ category: 'yoga-extreme' })).toThrow(ValidationError);
    expect(() => validateExercisePatch({ status: 'live' })).toThrow(ValidationError);
  });

  it('rejects overlong or short names', () => {
    expect(() => validateExercisePatch({ name: 'a' })).toThrow(ValidationError);
    expect(() => validateExercisePatch({ name: 'x'.repeat(121) })).toThrow(ValidationError);
  });

  it('rejects non-boolean is_premium', () => {
    expect(() => validateExercisePatch({ is_premium: 'yes' })).toThrow(ValidationError);
  });

  it('trims names', () => {
    expect(validateExercisePatch({ name: '  Squat  ' }).name).toBe('Squat');
  });

  it('ignores unknown keys (no mass assignment)', () => {
    const patch = validateExercisePatch({
      name: 'ok',
      popularity_score: 9999,
      user_id: 'attacker',
      created_at: 'now',
    });
    expect(patch).toEqual({ name: 'ok' });
  });
});

describe('validateMeshMapping', () => {
  it('accepts valid mapping with default asset key', () => {
    const m = validateMeshMapping({ muscleId: 'biceps-brachii', meshName: 'muscle_biceps-brachii_l' });
    expect(m.assetKey).toBe('anatomy_v1');
  });

  it('rejects injection-ish mesh names', () => {
    expect(() =>
      validateMeshMapping({ muscleId: 'x', meshName: 'a; drop table muscles' }),
    ).toThrow(ValidationError);
    expect(() => validateMeshMapping({ muscleId: 'x', meshName: '../../etc/passwd' })).toThrow(
      ValidationError,
    );
  });

  it('rejects bad muscle slugs', () => {
    expect(() => validateMeshMapping({ muscleId: 'Bad Slug!', meshName: 'ok_name' })).toThrow(
      ValidationError,
    );
  });
});

describe('redactSensitive', () => {
  it('redacts secret-looking keys', () => {
    const out = redactSensitive({
      name: 'bench',
      password: 'hunter2',
      api_key: 'sk-123',
      authorization: 'Bearer x',
      nested_token: 'abc',
    });
    expect(out.name).toBe('bench');
    expect(out.password).toBe('[redacted]');
    expect(out.api_key).toBe('[redacted]');
    expect(out.authorization).toBe('[redacted]');
    expect(out.nested_token).toBe('[redacted]');
  });
});
