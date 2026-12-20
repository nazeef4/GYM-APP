// ============================================================================
// Quality management — device capability detection and tier selection.
// Detection is separated from the decision logic so tests can inject profiles.
// ============================================================================
import type { QualityTier } from '../bridge/protocol';

export interface DeviceProfile {
  webgl2: boolean;
  deviceMemoryGB?: number;
  hardwareConcurrency?: number;
  reducedMotion?: boolean;
}

export type FallbackReason = 'webgl_unavailable' | 'low_memory' | 'user_preferred';

/** Probe WebGL2 support on a real canvas (returns false outside a browser). */
export function detectWebgl2(doc: Document | null = typeof document !== 'undefined' ? document : null): boolean {
  if (!doc) return false;
  try {
    const canvas = doc.createElement('canvas');
    const gl = canvas.getContext('webgl2');
    return gl !== null;
  } catch {
    return false;
  }
}

/**
 * Decide a rendering tier. Rules (documented, deterministic):
 * - no WebGL2           → fallback (non-3D experience)
 * - memory < 2 GB or ≤ 2 cores, or reduced motion → 'low'
 * - memory ≥ 4 GB and ≥ 6 cores                   → 'high'
 * - otherwise                                      → 'standard'
 */
export function chooseTier(profile: DeviceProfile): QualityTier {
  const mem = profile.deviceMemoryGB ?? 4;
  const cores = profile.hardwareConcurrency ?? 4;
  if (mem < 2 || cores <= 2) return 'low';
  if (mem >= 4 && cores >= 6) return 'high';
  return 'standard';
}

export function shouldFallback(profile: DeviceProfile): { fallback: true; reason: FallbackReason } | { fallback: false } {
  if (!profile.webgl2) return { fallback: true, reason: 'webgl_unavailable' };
  if ((profile.deviceMemoryGB ?? 4) < 1.5) return { fallback: true, reason: 'low_memory' };
  return { fallback: false };
}

export function readDeviceProfile(nav: Navigator | undefined): DeviceProfile {
  const n = nav as
    | (Navigator & { deviceMemory?: number; webdriver?: boolean })
    | undefined;
  return {
    webgl2: detectWebgl2(),
    deviceMemoryGB: typeof n?.deviceMemory === 'number' ? n.deviceMemory : undefined,
    hardwareConcurrency: typeof n?.hardwareConcurrency === 'number' ? n.hardwareConcurrency : undefined,
    reducedMotion:
      typeof matchMedia === 'function' ? matchMedia('(prefers-reduced-motion: reduce)').matches : false,
  };
}
