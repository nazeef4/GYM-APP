// ============================================================================
// FlexAnatomy JS Bridge — protocol definition & validation.
// The bridge is an UNTRUSTED boundary: every message from Flutter is validated
// here before any handler runs. Allow-listed types, size limits, field ranges.
// See docs/THREE_JS_ARCHITECTURE.md §Bridge.
// ============================================================================

export const PROTOCOL_VERSION = '1.0';
export const MAX_PAYLOAD_BYTES = 8192;

// ---------------------------------------------------------------- commands --
export const COMMAND_TYPES = [
  'init',
  'selectMuscle',
  'clearSelection',
  'setMultiSelect',
  'setView',
  'resetCamera',
  'loadExerciseModel',
  'playExercise',
  'pauseExercise',
  'replayExercise',
  'setSpeed',
  'setCameraPreset',
  'setQuality',
] as const;
export type CommandType = (typeof COMMAND_TYPES)[number];

export type QualityTier = 'low' | 'standard' | 'high';
export type BodyView = 'front' | 'back' | 'left' | 'right';
export type CameraPreset = 'front' | 'side' | 'three_quarter' | 'top';
export type ExerciseCategory = 'press' | 'pull' | 'squat' | 'hinge' | 'curl' | 'core' | 'raise';

export interface MeshMuscleEntry {
  muscleId: string;
  meshNames: string[];
}
export interface MeshManifest {
  assetKey: string;
  muscles: MeshMuscleEntry[];
}

export type FlutterCommand =
  | { type: 'init'; manifest: MeshManifest; quality?: QualityTier; glbUrl?: string }
  | { type: 'selectMuscle'; muscleId: string; additive?: boolean }
  | { type: 'clearSelection' }
  | { type: 'setMultiSelect'; enabled: boolean }
  | { type: 'setView'; view: BodyView }
  | { type: 'resetCamera' }
  | { type: 'loadExerciseModel'; url: string; clip?: string; category?: ExerciseCategory }
  | { type: 'playExercise' }
  | { type: 'pauseExercise' }
  | { type: 'replayExercise' }
  | { type: 'setSpeed'; speed: number }
  | { type: 'setCameraPreset'; preset: CameraPreset }
  | { type: 'setQuality'; tier: QualityTier };

// ----------------------------------------------------------------- events --
export const EVENT_TYPES = [
  'bridgeReady',
  'muscleSelected',
  'muscleDeselected',
  'selectionCleared',
  'cameraChanged',
  'animationState',
  'modelLoaded',
  'error',
  'fallback',
] as const;
export type EventType = (typeof EVENT_TYPES)[number];

export type ErrorCode =
  | 'webgl_unavailable'
  | 'model_load_failed'
  | 'invalid_command'
  | 'bridge_not_ready'
  | 'payload_too_large';

export type JsEvent =
  | { type: 'bridgeReady'; version: string; webgl2: boolean; quality: QualityTier }
  | { type: 'muscleSelected'; muscleId: string; meshName: string; multi: boolean }
  | { type: 'muscleDeselected'; muscleId: string }
  | { type: 'selectionCleared' }
  | { type: 'cameraChanged'; view: BodyView }
  | {
      type: 'animationState';
      state: 'idle' | 'playing' | 'paused';
      time: number;
      duration: number;
      clip: string;
    }
  | { type: 'modelLoaded'; kind: 'anatomy' | 'exercise'; url: string }
  | { type: 'error'; code: ErrorCode; message: string }
  | { type: 'fallback'; reason: string };

// -------------------------------------------------------------- validation --
export class BridgeValidationError extends Error {}

const SLUG_RE = /^[a-z0-9_-]{1,80}$/;
const ID_RE = /^[a-z0-9-]{1,64}$/;
/** Trusted CDN asset URL: https, single host, no query/hash, no path traversal. */
const ASSET_URL_RE = /^https:\/\/[a-z0-9.-]+\/[A-Za-z0-9/._-]+$/;
function requireAssetUrl(url: string): string {
  if (!ASSET_URL_RE.test(url) || url.includes('..'))
    throw new BridgeValidationError('url must be a trusted https CDN URL without traversal');
  return url;
}

function isRecord(v: unknown): v is Record<string, unknown> {
  return typeof v === 'object' && v !== null && !Array.isArray(v);
}
function requireString(o: Record<string, unknown>, key: string, re?: RegExp, max = 512): string {
  const v = o[key];
  if (typeof v !== 'string' || v.length === 0 || v.length > max)
    throw new BridgeValidationError(`field "${key}" must be a string (1..${max})`);
  if (re && !re.test(v)) throw new BridgeValidationError(`field "${key}" has invalid format`);
  return v;
}
function optionalString(o: Record<string, unknown>, key: string, re?: RegExp, max = 512): string | undefined {
  if (o[key] === undefined) return undefined;
  return requireString(o, key, re, max);
}
function requireEnum<T extends string>(o: Record<string, unknown>, key: string, values: readonly T[]): T {
  const v = o[key];
  if (typeof v !== 'string' || !(values as readonly string[]).includes(v))
    throw new BridgeValidationError(`field "${key}" must be one of: ${values.join(', ')}`);
  return v as T;
}

function validateManifest(raw: unknown): MeshManifest {
  if (!isRecord(raw)) throw new BridgeValidationError('manifest must be an object');
  const assetKey = requireString(raw, 'assetKey', SLUG_RE, 64);
  const muscles = raw['muscles'];
  if (!Array.isArray(muscles) || muscles.length === 0 || muscles.length > 200)
    throw new BridgeValidationError('manifest.muscles must be a non-empty array (≤200)');
  const seenMeshes = new Set<string>();
  const entries: MeshMuscleEntry[] = muscles.map((m) => {
    if (!isRecord(m)) throw new BridgeValidationError('manifest entry must be an object');
    const muscleId = requireString(m, 'muscleId', ID_RE);
    const names = m['meshNames'];
    if (!Array.isArray(names) || names.length === 0 || names.length > 8)
      throw new BridgeValidationError('meshNames must be an array of 1..8 names');
    const meshNames = names.map((n) => {
      if (typeof n !== 'string' || n.length > 96 || !/^[A-Za-z0-9_-]+$/.test(n))
        throw new BridgeValidationError('invalid mesh name');
      if (seenMeshes.has(n)) throw new BridgeValidationError(`duplicate mesh name: ${n}`);
      seenMeshes.add(n);
      return n;
    });
    return { muscleId, meshNames };
  });
  return { assetKey, muscles: entries };
}

/** Parse + fully validate a raw command string coming from Flutter. */
export function parseCommand(raw: string): FlutterCommand {
  if (typeof raw !== 'string') throw new BridgeValidationError('payload must be a string');
  const bytes = new TextEncoder().encode(raw).length;
  if (bytes > MAX_PAYLOAD_BYTES)
    throw new BridgeValidationError(`payload exceeds ${MAX_PAYLOAD_BYTES} bytes`);
  let parsed: unknown;
  try {
    parsed = JSON.parse(raw);
  } catch {
    throw new BridgeValidationError('payload is not valid JSON');
  }
  if (!isRecord(parsed)) throw new BridgeValidationError('payload must be a JSON object');
  const type = requireEnum(parsed, 'type', COMMAND_TYPES);

  switch (type) {
    case 'init': {
      const manifest = validateManifest(parsed['manifest']);
      const quality = parsed['quality'] === undefined
        ? undefined
        : requireEnum(parsed, 'quality', ['low', 'standard', 'high'] as const);
      const glbUrl = optionalString(parsed, 'glbUrl', undefined, 2048);
      if (glbUrl) requireAssetUrl(glbUrl);
      return { type: 'init', manifest, quality, glbUrl };
    }
    case 'selectMuscle': {
      const muscleId = requireString(parsed, 'muscleId', ID_RE);
      const additive = parsed['additive'];
      if (additive !== undefined && typeof additive !== 'boolean')
        throw new BridgeValidationError('additive must be boolean');
      return { type: 'selectMuscle', muscleId, additive };
    }
    case 'clearSelection':
    case 'resetCamera':
    case 'playExercise':
    case 'pauseExercise':
    case 'replayExercise':
      return { type };
    case 'setMultiSelect': {
      const enabled = parsed['enabled'];
      if (typeof enabled !== 'boolean')
        throw new BridgeValidationError('enabled must be boolean');
      return { type: 'setMultiSelect', enabled };
    }
    case 'setView':
      return { type, view: requireEnum(parsed, 'view', ['front', 'back', 'left', 'right'] as const) };
    case 'loadExerciseModel': {
      const url = requireString(parsed, 'url', undefined, 2048);
      requireAssetUrl(url);
      const clip = optionalString(parsed, 'clip', SLUG_RE, 96);
      const category = parsed['category'] === undefined
        ? undefined
        : requireEnum(parsed, 'category', ['press', 'pull', 'squat', 'hinge', 'curl', 'core', 'raise'] as const);
      return { type: 'loadExerciseModel', url, clip, category };
    }
    case 'setSpeed': {
      const speed = parsed['speed'];
      if (typeof speed !== 'number' || !Number.isFinite(speed) || speed < 0.1 || speed > 2)
        throw new BridgeValidationError('speed must be a number in [0.1, 2]');
      return { type: 'setSpeed', speed };
    }
    case 'setCameraPreset':
      return { type, preset: requireEnum(parsed, 'preset', ['front', 'side', 'three_quarter', 'top'] as const) };
    case 'setQuality':
      return { type, tier: requireEnum(parsed, 'tier', ['low', 'standard', 'high'] as const) };
    default: {
      const never: never = type;
      throw new BridgeValidationError(`unhandled type ${String(never)}`);
    }
  }
}

/** Serialize an outgoing event with a hard size guard. */
export function serializeEvent(ev: JsEvent): string {
  const json = JSON.stringify(ev);
  if (new TextEncoder().encode(json).length > MAX_PAYLOAD_BYTES)
    throw new BridgeValidationError('outgoing event exceeds size limit');
  return json;
}

/**
 * Origins allowed to deliver DOM-level messages (defense in depth; the primary
 * channel is the WebView JavaScriptChannel, but any window.postMessage traffic
 * is rejected unless the origin is trusted).
 */
export const TRUSTED_ORIGINS = new Set([
  'https://appassets.androidplatform.net', // WebViewAssetLoader (Android)
  'https://appassets.androidplatform.net', // (iOS WKAssetLoader equivalent)
  'null', // file: origins report "null"
  'http://localhost:5173', // vite dev server
  'http://127.0.0.1:5173',
]);
export function isTrustedOrigin(origin: string): boolean {
  return TRUSTED_ORIGINS.has(origin);
}
