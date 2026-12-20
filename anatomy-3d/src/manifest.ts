// ============================================================================
// MeshManifest index — maps GLB mesh names ↔ muscle ids.
// The manifest is generated from the muscle_mesh_mappings table (admin-managed)
// and shipped to the WebView by Flutter during `init`.
// ============================================================================
import type { MeshManifest } from './bridge/protocol';

export class ManifestIndex {
  private readonly byMesh = new Map<string, string>();
  private readonly byMuscle = new Map<string, string[]>();

  constructor(readonly manifest: MeshManifest) {
    for (const entry of manifest.muscles) {
      this.byMuscle.set(entry.muscleId, entry.meshNames);
      for (const name of entry.meshNames) this.byMesh.set(name, entry.muscleId);
    }
  }

  muscleForMesh(meshName: string): string | null {
    return this.byMesh.get(meshName) ?? null;
  }

  meshesForMuscle(muscleId: string): string[] {
    return this.byMuscle.get(muscleId) ?? [];
  }

  hasMuscle(muscleId: string): boolean {
    return this.byMuscle.has(muscleId);
  }

  allMuscleIds(): string[] {
    return [...this.byMuscle.keys()];
  }

  get muscleCount(): number {
    return this.byMuscle.size;
  }

  get meshCount(): number {
    return this.byMesh.size;
  }
}
