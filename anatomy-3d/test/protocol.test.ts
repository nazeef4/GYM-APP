import { describe, expect, it } from 'vitest';
import {
  BridgeValidationError,
  MAX_PAYLOAD_BYTES,
  isTrustedOrigin,
  parseCommand,
  serializeEvent,
} from '../src/bridge/protocol';

const manifest = {
  assetKey: 'anatomy_v1',
  muscles: [{ muscleId: 'biceps-brachii', meshNames: ['muscle_biceps-brachii_l', 'muscle_biceps-brachii_r'] }],
};

describe('parseCommand — valid inputs', () => {
  it('accepts init with manifest', () => {
    const cmd = parseCommand(JSON.stringify({ type: 'init', manifest, quality: 'high' }));
    expect(cmd.type).toBe('init');
    if (cmd.type === 'init') {
      expect(cmd.manifest.muscles[0].muscleId).toBe('biceps-brachii');
      expect(cmd.quality).toBe('high');
    }
  });

  it('accepts selectMuscle, setView, setSpeed in range', () => {
    expect(parseCommand(JSON.stringify({ type: 'selectMuscle', muscleId: 'quadriceps' }))).toEqual({
      type: 'selectMuscle',
      muscleId: 'quadriceps',
      additive: undefined,
    });
    expect(parseCommand(JSON.stringify({ type: 'setView', view: 'back' }))).toEqual({
      type: 'setView',
      view: 'back',
    });
    expect(parseCommand(JSON.stringify({ type: 'setSpeed', speed: 0.5 }))).toEqual({
      type: 'setSpeed',
      speed: 0.5,
    });
  });

  it('accepts CDN https URLs only', () => {
    const cmd = parseCommand(
      JSON.stringify({ type: 'loadExerciseModel', url: 'https://cdn.flexanatomy.app/animations/squat.glb' }),
    );
    expect(cmd.type).toBe('loadExerciseModel');
  });
});

describe('parseCommand — rejects untrusted/invalid input', () => {
  const cases: Array<[string, string]> = [
    ['unknown type', JSON.stringify({ type: 'evalJavaScript', code: 'alert(1)' })],
    ['missing muscleId', JSON.stringify({ type: 'selectMuscle' })],
    ['bad muscleId format', JSON.stringify({ type: 'selectMuscle', muscleId: 'DROP TABLE' })],
    ['view typo', JSON.stringify({ type: 'setView', view: 'up' })],
    ['speed out of range', JSON.stringify({ type: 'setSpeed', speed: 12 })],
    ['speed NaN', JSON.stringify({ type: 'setSpeed', speed: 'fast' })],
    ['non-https url', JSON.stringify({ type: 'loadExerciseModel', url: 'http://evil.test/x.glb' })],
    ['javascript url', JSON.stringify({ type: 'loadExerciseModel', url: 'https://x.test/a.glb" onload="evil' })],
    ['traversal url', JSON.stringify({ type: 'loadExerciseModel', url: 'https://cdn.flexanatomy.app/../secrets.glb' })],
    ['not json', '{type:selectMuscle}'],
    ['array payload', '[]'],
    ['empty manifest', JSON.stringify({ type: 'init', manifest: { assetKey: 'a', muscles: [] } })],
    ['duplicate mesh in manifest', JSON.stringify({
      type: 'init',
      manifest: { assetKey: 'a', muscles: [
        { muscleId: 'x', meshNames: ['m1'] },
        { muscleId: 'y', meshNames: ['m1'] },
      ] },
    })],
  ];
  for (const [name, payload] of cases) {
    it(`rejects ${name}`, () => {
      expect(() => parseCommand(payload)).toThrow(BridgeValidationError);
    });
  }

  it('rejects payloads over the byte limit', () => {
    const big = JSON.stringify({ type: 'selectMuscle', muscleId: 'a'.repeat(MAX_PAYLOAD_BYTES) });
    expect(() => parseCommand(big)).toThrow(/exceeds/);
  });
});

describe('serializeEvent', () => {
  it('serializes events', () => {
    expect(serializeEvent({ type: 'selectionCleared' })).toBe('{"type":"selectionCleared"}');
  });
  it('refuses oversized events', () => {
    expect(() =>
      serializeEvent({ type: 'error', code: 'invalid_command', message: 'x'.repeat(MAX_PAYLOAD_BYTES) }),
    ).toThrow(/size limit/);
  });
});

describe('isTrustedOrigin', () => {
  it('trusts the WebView asset origin', () => {
    expect(isTrustedOrigin('https://appassets.androidplatform.net')).toBe(true);
  });
  it('rejects arbitrary origins', () => {
    expect(isTrustedOrigin('https://evil.example.com')).toBe(false);
  });
});
