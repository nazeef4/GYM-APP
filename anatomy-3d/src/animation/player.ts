// ============================================================================
// AnimationPlayer — play / pause / replay / speed control over an
// AnimationMixer. Keeps a strict state machine so Flutter can mirror UI state.
// Works headless (no renderer) which is why the state machine is unit-tested.
// ============================================================================
import { AnimationAction, AnimationClip, AnimationMixer, LoopRepeat, Object3D } from 'three';

export type PlayerState = 'idle' | 'playing' | 'paused';

export interface PlayerSnapshot {
  state: PlayerState;
  time: number;
  duration: number;
  clip: string;
}

export class AnimationPlayer {
  private mixer: AnimationMixer | null = null;
  private action: AnimationAction | null = null;
  private clipName = '';
  private state: PlayerState = 'idle';
  private speed = 1;

  /** Bind a new clip (creates its mixer on the provided root object). */
  load(root: Object3D, clip: AnimationClip): void {
    this.stop();
    this.mixer = new AnimationMixer(root);
    this.action = this.mixer.clipAction(clip);
    this.clipName = clip.name || 'clip';
    this.state = 'idle';
  }

  play(): void {
    if (!this.action) return;
    if (this.state === 'playing') return;
    if (this.state === 'idle') {
      this.action.reset();
      this.action.setLoop(LoopRepeat, Infinity);
      this.action.clampWhenFinished = false;
    }
    this.action.paused = false;
    this.action.timeScale = this.speed;
    this.action.play();
    this.state = 'playing';
  }

  pause(): void {
    if (!this.action || this.state !== 'playing') return;
    this.action.paused = true;
    this.state = 'paused';
  }

  resume(): void {
    if (this.state === 'paused') this.play();
  }

  replay(): void {
    if (!this.action) return;
    this.action.reset();
    this.action.paused = false;
    this.action.timeScale = this.speed;
    this.action.play();
    this.state = 'playing';
  }

  /** 0.25–2.0; slow-motion is a premium feature gated in Flutter, not here. */
  setSpeed(speed: number): void {
    if (!Number.isFinite(speed) || speed < 0.1 || speed > 2) return;
    this.speed = speed;
    if (this.action) this.action.timeScale = speed;
  }

  getSpeed(): number {
    return this.speed;
  }

  /** Advance the mixer; call once per animation frame. */
  update(deltaSeconds: number): void {
    if (this.mixer && this.state === 'playing') this.mixer.update(deltaSeconds);
  }

  stop(): void {
    if (this.action) this.action.stop();
    if (this.mixer) this.mixer.stopAllAction();
    this.mixer = null;
    this.action = null;
    this.state = 'idle';
    this.clipName = '';
  }

  snapshot(): PlayerSnapshot {
    const duration = this.action ? this.action.getClip().duration : 0;
    const time = this.action ? this.action.time % Math.max(duration, 1e-6) : 0;
    return { state: this.state, time, duration, clip: this.clipName };
  }

  getState(): PlayerState {
    return this.state;
  }
}

/** Helper: a clip that holds the root still (used for anatomy idle state). */
export function idleClip(name = 'idle'): AnimationClip {
  return new AnimationClip(name, 1, []);
}
