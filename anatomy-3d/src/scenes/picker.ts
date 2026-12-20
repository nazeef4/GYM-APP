// ============================================================================
// Picker — tap-vs-drag disambiguation and multi-select state for muscle taps.
// Pure logic (no renderer), fully unit-tested.
// ============================================================================

export interface PointerSample {
  x: number;
  y: number;
  /** performance.now() ms */
  t: number;
}

export const TAP_MAX_DISTANCE_PX = 10;
export const TAP_MAX_DURATION_MS = 180;

/** A gesture is a tap only if it stayed within a small radius and duration. */
export function isTap(
  down: PointerSample,
  up: PointerSample,
  maxDistancePx = TAP_MAX_DISTANCE_PX,
  maxDurationMs = TAP_MAX_DURATION_MS,
): boolean {
  const dx = up.x - down.x;
  const dy = up.y - down.y;
  const distance = Math.hypot(dx, dy);
  const duration = up.t - down.t;
  return distance <= maxDistancePx && duration <= maxDurationMs && duration >= 0;
}

/**
 * Selection model: a single tap selects; with `additive` (multi-select mode)
 * further taps toggle membership. Re-selecting an already-selected muscle in
 * single mode keeps it selected (idempotent).
 */
export class SelectionState {
  private readonly selected = new Set<string>();

  toggle(muscleId: string, additive: boolean): { changed: boolean; selected: string[] } {
    if (!additive) {
      const alreadyOnly =
        this.selected.size === 1 && this.selected.has(muscleId);
      this.selected.clear();
      this.selected.add(muscleId);
      return { changed: !alreadyOnly, selected: this.list() };
    }
    if (this.selected.has(muscleId)) this.selected.delete(muscleId);
    else this.selected.add(muscleId);
    return { changed: true, selected: this.list() };
  }

  select(muscleId: string): { changed: boolean; selected: string[] } {
    if (this.selected.has(muscleId)) return { changed: false, selected: this.list() };
    this.selected.add(muscleId);
    return { changed: true, selected: this.list() };
  }

  deselect(muscleId: string): { changed: boolean; selected: string[] } {
    if (!this.selected.has(muscleId)) return { changed: false, selected: this.list() };
    this.selected.delete(muscleId);
    return { changed: true, selected: this.list() };
  }

  clear(): string[] {
    const prev = this.list();
    this.selected.clear();
    return prev;
  }

  has(muscleId: string): boolean {
    return this.selected.has(muscleId);
  }

  list(): string[] {
    return [...this.selected];
  }

  get size(): number {
    return this.selected.size;
  }
}
