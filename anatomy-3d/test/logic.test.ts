import { describe, expect, it } from 'vitest';
import { ManifestIndex } from '../src/manifest';
import { SelectionState, isTap } from '../src/scenes/picker';
import { chooseTier, shouldFallback, type DeviceProfile } from '../src/quality/qualityManager';

describe('ManifestIndex', () => {
  const index = new ManifestIndex({
    assetKey: 'anatomy_v1',
    muscles: [
      { muscleId: 'biceps-brachii', meshNames: ['muscle_biceps-brachii_l', 'muscle_biceps-brachii_r'] },
      { muscleId: 'rectus-abdominis', meshNames: ['muscle_rectus-abdominis'] },
    ],
  });

  it('maps meshes → muscle both ways', () => {
    expect(index.muscleForMesh('muscle_biceps-brachii_l')).toBe('biceps-brachii');
    expect(index.muscleForMesh('muscle_biceps-brachii_r')).toBe('biceps-brachii');
    expect(index.muscleForMesh('muscle_rectus-abdominis')).toBe('rectus-abdominis');
    expect(index.muscleForMesh('muscle_head')).toBeNull();
  });

  it('returns all meshes for a muscle (left/right selection)', () => {
    expect(index.meshesForMuscle('biceps-brachii')).toEqual([
      'muscle_biceps-brachii_l',
      'muscle_biceps-brachii_r',
    ]);
  });

  it('exposes counts and existence checks', () => {
    expect(index.muscleCount).toBe(2);
    expect(index.meshCount).toBe(3);
    expect(index.hasMuscle('quadriceps')).toBe(false);
  });
});

describe('isTap', () => {
  it('accepts a short, small movement as a tap', () => {
    expect(isTap({ x: 100, y: 100, t: 0 }, { x: 104, y: 103, t: 120 })).toBe(true);
  });
  it('rejects a drag (camera rotation)', () => {
    expect(isTap({ x: 100, y: 100, t: 0 }, { x: 160, y: 120, t: 300 })).toBe(false);
  });
  it('rejects a long press', () => {
    expect(isTap({ x: 100, y: 100, t: 0 }, { x: 101, y: 100, t: 500 })).toBe(false);
  });
  it('rejects movement beyond the pixel threshold even if fast', () => {
    expect(isTap({ x: 100, y: 100, t: 0 }, { x: 112, y: 100, t: 80 })).toBe(false);
  });
});

describe('SelectionState', () => {
  it('single-select replaces the previous selection', () => {
    const s = new SelectionState();
    s.select('a');
    const r = s.toggle('b', false);
    expect(r.selected).toEqual(['b']);
    expect(s.has('a')).toBe(false);
  });

  it('additive mode toggles membership', () => {
    const s = new SelectionState();
    s.toggle('a', true);
    s.toggle('b', true);
    expect(s.list().sort()).toEqual(['a', 'b']);
    s.toggle('a', true);
    expect(s.list()).toEqual(['b']);
  });

  it('idempotent re-select in single mode reports no change', () => {
    const s = new SelectionState();
    s.select('a');
    expect(s.toggle('a', false).changed).toBe(false);
  });

  it('clear returns previous selection and empties state', () => {
    const s = new SelectionState();
    s.select('a');
    expect(s.clear()).toEqual(['a']);
    expect(s.size).toBe(0);
  });
});

describe('chooseTier / shouldFallback', () => {
  const base: DeviceProfile = { webgl2: true };
  it('falls back without WebGL2', () => {
    expect(shouldFallback({ webgl2: false })).toEqual({ fallback: true, reason: 'webgl_unavailable' });
  });
  it('falls back on very low memory', () => {
    expect(shouldFallback({ webgl2: true, deviceMemoryGB: 1 })).toEqual({
      fallback: true,
      reason: 'low_memory',
    });
  });
  it('chooses low tier for weak devices', () => {
    expect(chooseTier({ ...base, deviceMemoryGB: 1.5, hardwareConcurrency: 4 })).toBe('low');
    expect(chooseTier({ ...base, deviceMemoryGB: 6, hardwareConcurrency: 2 })).toBe('low');
  });
  it('chooses high tier for strong devices', () => {
    expect(chooseTier({ ...base, deviceMemoryGB: 8, hardwareConcurrency: 8 })).toBe('high');
  });
  it('defaults to standard', () => {
    expect(chooseTier(base)).toBe('standard');
    expect(chooseTier({ ...base, deviceMemoryGB: 3, hardwareConcurrency: 4 })).toBe('standard');
  });
});
