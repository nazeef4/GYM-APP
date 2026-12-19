// ============================================================================
// AnatomyScene — rendering, camera, raycast selection, highlighting, view
// presets, quality tiers, and exercise animation playback. Emits validated
// JsEvents back to Flutter through the injected `emit` callback.
// ============================================================================
import * as THREE from 'three';
import { OrbitControls } from 'three/addons/controls/OrbitControls.js';
import { ManifestIndex } from '../manifest';
import { SelectionState, isTap, type PointerSample } from './picker';
import { AnimationPlayer } from '../animation/player';
import { buildStandInBody } from '../standIn/body';
import { buildExerciseClip, buildRig, categoryForExercise, type ExerciseCategory } from '../standIn/rig';
import type { BodyView, CameraPreset, JsEvent, MeshManifest, QualityTier } from '../bridge/protocol';

const VIEW_POSITIONS: Record<BodyView, [number, number, number]> = {
  front: [0, 1.1, 2.6],
  back: [0, 1.1, -2.6],
  left: [-2.6, 1.1, 0],
  right: [2.6, 1.1, 0],
};
const PRESET_POSITIONS: Record<CameraPreset, [number, number, number]> = {
  front: [0, 1.1, 2.6],
  side: [2.6, 1.1, 0.2],
  three_quarter: [1.8, 1.3, 1.9],
  top: [0, 3.2, 0.7],
};
const HIGHLIGHT = new THREE.Color('#ff5c7a');
const REST = new THREE.Color('#6b7a90');

export interface AnatomySceneOptions {
  container: HTMLElement;
  emit: (event: JsEvent) => void;
}

export class AnatomyScene {
  private renderer: THREE.WebGLRenderer;
  private scene = new THREE.Scene();
  private camera: THREE.PerspectiveCamera;
  private controls: OrbitControls;
  private raycaster = new THREE.Raycaster();
  private pointerNdc = new THREE.Vector2();

  private manifest: ManifestIndex | null = null;
  private readonly selection = new SelectionState();
  private multiSelect = false;

  private bodyGroup: THREE.Group | null = null;
  private exerciseRoot: THREE.Object3D | null = null;
  /** muscleId → meshes (may be several: left/right or two-piece muscles) */
  private readonly muscleMeshes = new Map<string, THREE.Mesh[]>();
  private readonly savedColors = new Map<THREE.Mesh, THREE.Color>();

  private readonly player = new AnimationPlayer();
  private mode: 'anatomy' | 'exercise' = 'anatomy';

  private camTarget: THREE.Vector3 | null = null;
  private camTweenDone = true;
  private down: PointerSample | null = null;

  private raf = 0;
  private lastT = 0;
  private stateEmitAcc = 0;
  private disposed = false;

  private readonly opts: AnatomySceneOptions;

  constructor(options: AnatomySceneOptions) {
    this.opts = options;
    const { container } = options;

    this.renderer = new THREE.WebGLRenderer({ antialias: true, alpha: false });
    this.renderer.setClearColor('#0a0c10', 1);
    container.appendChild(this.renderer.domElement);

    this.camera = new THREE.PerspectiveCamera(40, 1, 0.1, 60);
    this.camera.position.set(...VIEW_POSITIONS.front);

    this.controls = new OrbitControls(this.camera, this.renderer.domElement);
    this.controls.target.set(0, 1.0, 0);
    this.controls.enableDamping = true;
    this.controls.dampingFactor = 0.08;
    this.controls.minDistance = 1.0;
    this.controls.maxDistance = 6;
    this.controls.enablePan = false;

    const ambient = new THREE.AmbientLight(0xffffff, 0.55);
    const key = new THREE.DirectionalLight(0xffffff, 1.1);
    key.position.set(2.5, 4, 3);
    const rim = new THREE.DirectionalLight(0x4f8cff, 0.5);
    rim.position.set(-2, 2, -3);
    this.scene.add(ambient, key, rim);

    this.renderer.domElement.addEventListener('pointerdown', this.onPointerDown);
    this.renderer.domElement.addEventListener('pointerup', this.onPointerUp);
    window.addEventListener('resize', this.onResize);
    this.onResize();
  }

  // ------------------------------------------------------------------ init --
  init(manifest: MeshManifest, tier: QualityTier): void {
    this.manifest = new ManifestIndex(manifest);
    this.setQuality(tier);
    this.buildBody();
    this.startLoop();
  }

  /** Load either the production GLB (glbUrl) or the stand-in figure. */
  async loadAnatomyModel(glbUrl?: string): Promise<void> {
    if (glbUrl) {
      try {
        const { GLTFLoader } = await import('three/addons/loaders/GLTFLoader.js');
        const loader = new GLTFLoader();
        const gltf = await loader.loadAsync(glbUrl);
        this.setBody(gltf.scene);
        this.opts.emit({ type: 'modelLoaded', kind: 'anatomy', url: glbUrl });
        return;
      } catch {
        this.opts.emit({
          type: 'error',
          code: 'model_load_failed',
          message: 'anatomy model failed to load; using stand-in',
        });
      }
    }
    this.buildBody();
    this.opts.emit({ type: 'modelLoaded', kind: 'anatomy', url: 'stand-in' });
  }

  private buildBody(): void {
    this.setBody(buildStandInBody());
  }

  private setBody(group: THREE.Group): void {
    if (this.bodyGroup) {
      this.scene.remove(this.bodyGroup);
      disposeTree(this.bodyGroup);
    }
    this.bodyGroup = group;
    this.scene.add(group);
    this.indexMuscleMeshes(group);
  }

  private indexMuscleMeshes(root: THREE.Object3D): void {
    this.muscleMeshes.clear();
    this.savedColors.clear();
    if (!this.manifest) return;
    const nameToMuscle = new Map<string, string>();
    for (const entry of this.manifest.manifest.muscles)
      for (const mesh of entry.meshNames) nameToMuscle.set(mesh, entry.muscleId);

    root.traverse((obj) => {
      if (obj instanceof THREE.Mesh && nameToMuscle.has(obj.name)) {
        const muscleId = nameToMuscle.get(obj.name)!;
        const list = this.muscleMeshes.get(muscleId) ?? [];
        list.push(obj);
        this.muscleMeshes.set(muscleId, list);
      }
    });
  }

  // -------------------------------------------------------------- selection --
  private onPointerDown = (e: PointerEvent): void => {
    this.down = { x: e.clientX, y: e.clientY, t: performance.now() };
  };

  private onPointerUp = (e: PointerEvent): void => {
    if (!this.down || this.mode !== 'anatomy') return;
    const up: PointerSample = { x: e.clientX, y: e.clientY, t: performance.now() };
    const wasTap = isTap(this.down, up);
    this.down = null;
    if (!wasTap) return; // camera gesture — not a selection

    const rect = this.renderer.domElement.getBoundingClientRect();
    this.pointerNdc.x = ((e.clientX - rect.left) / rect.width) * 2 - 1;
    this.pointerNdc.y = -((e.clientY - rect.top) / rect.height) * 2 + 1;
    this.raycaster.setFromCamera(this.pointerNdc, this.camera);
    const targets = this.bodyGroup ? [this.bodyGroup] : [];
    const hits = this.raycaster.intersectObjects(targets, true);
    const hit = hits.find((h) => h.object instanceof THREE.Mesh && h.object.name.startsWith('muscle_'));
    if (!hit || !this.manifest) return;
    const mesh = hit.object as THREE.Mesh;
    const muscleId = this.manifest.muscleForMesh(mesh.name);
    if (!muscleId) return;

    const { changed, selected } = this.selection.toggle(muscleId, this.multiSelect);
    this.syncHighlights(selected);
    if (changed) {
      if (selected.includes(muscleId)) {
        this.opts.emit({ type: 'muscleSelected', muscleId, meshName: mesh.name, multi: selected.length > 1 });
      } else {
        this.opts.emit({ type: 'muscleDeselected', muscleId });
      }
    }
  };

  /** Programmatic selection from Flutter (search results, deep links). */
  selectMuscle(muscleId: string, additive: boolean): void {
    if (!this.manifest?.hasMuscle(muscleId)) {
      this.opts.emit({ type: 'error', code: 'invalid_command', message: `unknown muscle ${muscleId}` });
      return;
    }
    const { changed, selected } = this.selection.toggle(muscleId, additive || this.multiSelect);
    this.syncHighlights(selected);
    if (changed && selected.includes(muscleId)) {
      const meshes = this.muscleMeshes.get(muscleId) ?? [];
      this.opts.emit({
        type: 'muscleSelected',
        muscleId,
        meshName: meshes[0]?.name ?? muscleId,
        multi: selected.length > 1,
      });
    } else if (changed) {
      this.opts.emit({ type: 'muscleDeselected', muscleId });
    }
  }

  clearSelection(): void {
    const prev = this.selection.clear();
    this.syncHighlights([]);
    if (prev.length > 0) this.opts.emit({ type: 'selectionCleared' });
  }

  setMultiSelect(enabled: boolean): void {
    this.multiSelect = enabled;
  }

  private syncHighlights(selected: string[]): void {
    const selectedSet = new Set(selected);
    // restore everything
    for (const [mesh, color] of this.savedColors) {
      const mat = mesh.material as THREE.MeshStandardMaterial;
      mat.color.copy(color);
      mat.emissive.setScalar(0);
    }
    this.savedColors.clear();
    // highlight current selection
    for (const muscleId of selectedSet) {
      for (const mesh of this.muscleMeshes.get(muscleId) ?? []) {
        const mat = mesh.material as THREE.MeshStandardMaterial;
        if (!this.savedColors.has(mesh)) this.savedColors.set(mesh, mat.color.clone());
        mat.color.copy(HIGHLIGHT);
        mat.emissive.copy(HIGHLIGHT).multiplyScalar(0.35);
      }
    }
  }

  // ---------------------------------------------------------------- camera --
  private flyTo(pos: [number, number, number]): void {
    this.camTarget = new THREE.Vector3(...pos);
    this.camTweenDone = false;
  }

  setView(view: BodyView): void {
    this.flyTo(VIEW_POSITIONS[view]);
    this.opts.emit({ type: 'cameraChanged', view });
  }

  setCameraPreset(preset: CameraPreset): void {
    this.flyTo(PRESET_POSITIONS[preset]);
    const view: BodyView =
      preset === 'front' ? 'front' : preset === 'side' ? 'right' : 'front';
    this.opts.emit({ type: 'cameraChanged', view });
  }

  resetCamera(): void {
    this.controls.target.set(0, 1.0, 0);
    this.flyTo(VIEW_POSITIONS.front);
    this.opts.emit({ type: 'cameraChanged', view: 'front' });
  }

  // --------------------------------------------------------------- quality --
  setQuality(tier: QualityTier): void {
    const dpr = window.devicePixelRatio || 1;
    const ratio = tier === 'low' ? 1 : tier === 'standard' ? Math.min(dpr, 1.5) : Math.min(dpr, 2);
    this.renderer.setPixelRatio(ratio);
    this.renderer.shadowMap.enabled = tier !== 'low';
    this.onResize();
  }

  // ------------------------------------------------------------ exercise ----
  async loadExerciseModel(url: string, clipName?: string, category?: ExerciseCategory): Promise<void> {
    this.clearExercise();
    this.mode = 'exercise';
    if (this.bodyGroup) this.bodyGroup.visible = false;

    const useDemo = category !== undefined;
    if (useDemo) {
      // dev/procedural stand-in path (PRD assumption #2)
      const rig = buildRig();
      this.exerciseRoot = rig.root;
      this.scene.add(rig.root);
      const clip = buildExerciseClip(category, clipName ?? 'demo');
      this.player.load(rig.root, clip);
      this.opts.emit({ type: 'modelLoaded', kind: 'exercise', url: 'demo-rig' });
      this.player.play();
      this.emitState();
      return;
    }

    try {
      const { GLTFLoader } = await import('three/addons/loaders/GLTFLoader.js');
      const loader = new GLTFLoader();
      const gltf = await loader.loadAsync(url);
      this.exerciseRoot = gltf.scene;
      this.scene.add(gltf.scene);
      const clips = gltf.animations;
      if (clips.length === 0) throw new Error('no animation clips in asset');
      const clip = clips.find((c) => c.name === clipName) ?? clips[0];
      this.player.load(gltf.scene, clip);
      this.opts.emit({ type: 'modelLoaded', kind: 'exercise', url });
      this.player.play();
      this.emitState();
    } catch {
      this.opts.emit({
        type: 'error',
        code: 'model_load_failed',
        message: 'exercise animation failed to load',
      });
    }
  }

  /** Convenience: exercise slug + backend category hint → demo or asset. */
  async loadExercise(slug: string, category?: ExerciseCategory): Promise<void> {
    await this.loadExerciseModel(
      `https://cdn.flexanatomy.app/animations/${slug}.glb`,
      slug,
      categoryForExercise(slug, category),
    );
  }

  play(): void {
    this.player.play();
    this.emitState();
  }
  pause(): void {
    this.player.pause();
    this.emitState();
  }
  replay(): void {
    this.player.replay();
    this.emitState();
  }
  setSpeed(speed: number): void {
    this.player.setSpeed(speed);
    this.emitState();
  }

  exitTutorial(): void {
    this.clearExercise();
    this.mode = 'anatomy';
    if (this.bodyGroup) this.bodyGroup.visible = true;
    this.emitState();
  }

  private clearExercise(): void {
    this.player.stop();
    if (this.exerciseRoot) {
      this.scene.remove(this.exerciseRoot);
      disposeTree(this.exerciseRoot);
      this.exerciseRoot = null;
    }
  }

  private emitState(): void {
    const snap = this.player.snapshot();
    this.opts.emit({
      type: 'animationState',
      state: snap.state,
      time: snap.time,
      duration: snap.duration,
      clip: snap.clip,
    });
  }

  // ----------------------------------------------------------------- loop ---
  private startLoop(): void {
    this.lastT = performance.now();
    const tick = (): void => {
      if (this.disposed) return;
      this.raf = requestAnimationFrame(tick);
      const now = performance.now();
      const dt = Math.min((now - this.lastT) / 1000, 0.1);
      this.lastT = now;

      // camera fly-to
      if (this.camTarget) {
        this.camera.position.lerp(this.camTarget, 1 - Math.exp(-dt * 7));
        if (this.camera.position.distanceTo(this.camTarget) < 0.02) {
          this.camera.position.copy(this.camTarget);
          this.camTarget = null;
          this.camTweenDone = true;
          void this.camTweenDone;
        }
      }
      this.controls.update();
      this.player.update(dt);

      // throttle animation state to ~4 Hz while playing
      this.stateEmitAcc += dt;
      if (this.stateEmitAcc >= 0.25 && this.player.getState() === 'playing') {
        this.stateEmitAcc = 0;
        this.emitState();
      }

      this.renderer.render(this.scene, this.camera);
    };
    this.raf = requestAnimationFrame(tick);
  }

  private onResize = (): void => {
    const parent = this.renderer.domElement.parentElement;
    if (!parent) return;
    const w = parent.clientWidth || window.innerWidth;
    const h = parent.clientHeight || window.innerHeight;
    this.renderer.setSize(w, h, false);
    this.camera.aspect = w / Math.max(h, 1);
    this.camera.updateProjectionMatrix();
  };

  dispose(): void {
    this.disposed = true;
    cancelAnimationFrame(this.raf);
    this.renderer.domElement.removeEventListener('pointerdown', this.onPointerDown);
    this.renderer.domElement.removeEventListener('pointerup', this.onPointerUp);
    window.removeEventListener('resize', this.onResize);
    this.clearExercise();
    if (this.bodyGroup) disposeTree(this.bodyGroup);
    this.controls.dispose();
    this.renderer.dispose();
    this.renderer.domElement.remove();
  }
}

function disposeTree(root: THREE.Object3D): void {
  root.traverse((obj) => {
    if (obj instanceof THREE.Mesh) {
      obj.geometry.dispose();
      const mats = Array.isArray(obj.material) ? obj.material : [obj.material];
      for (const m of mats) m.dispose();
    }
  });
}

export { REST };
