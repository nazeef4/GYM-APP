// ============================================================================
// Procedural exercise rig — dev stand-in for per-exercise Blender GLB clips
// (PRD assumption #2). Each exercise category gets a DISTINCT clip generated
// from its movement pattern; production replaces these with authored GLBs
// referenced by exercise_animations.asset_key.
// ============================================================================
import {
  AnimationClip,
  Group,
  Mesh,
  MeshStandardMaterial,
  Object3D,
  SphereGeometry,
  VectorKeyframeTrack,
  CapsuleGeometry,
  BoxGeometry,
} from 'three';

import type { ExerciseCategory } from '../bridge/protocol';

export type { ExerciseCategory };

export interface Rig {
  root: Group;
  joints: Record<string, Object3D>;
}

function node(name: string, parent: Object3D, pos: [number, number, number]): Object3D {
  const o = new Object3D();
  o.name = name;
  o.position.set(pos[0], pos[1], pos[2]);
  parent.add(o);
  return o;
}

function limb(parent: Object3D, name: string, offset: [number, number, number], len: number, r: number): Object3D {
  const holder = node(name, parent, offset);
  const mesh = new Mesh(
    new CapsuleGeometry(r, len, 5, 10),
    new MeshStandardMaterial({ color: '#3d4759', roughness: 0.7 }),
  );
  mesh.position.y = -len / 2 - r;
  mesh.name = `${name}_mesh`;
  holder.add(mesh);
  return holder;
}

/**
 * Build a simple articulated figure. Rest pose: standing, arms hanging.
 * Joint axes: rotation.x > 0 bends limbs forward/down for demo purposes.
 */
export function buildRig(): Rig {
  const root = new Group();
  root.name = 'rig';

  const hips = node('hips', root, [0, 0.95, 0]);
  const torso = node('torso', hips, [0, 0.1, 0]);
  const head = new Mesh(
    new SphereGeometry(0.1, 16, 12),
    new MeshStandardMaterial({ color: '#3d4759', roughness: 0.7 }),
  );
  head.name = 'rig_head';
  head.position.y = 0.32;
  torso.add(head);
  const chest = new Mesh(
    new BoxGeometry(0.3, 0.3, 0.16),
    new MeshStandardMaterial({ color: '#46536a', roughness: 0.7 }),
  );
  chest.name = 'rig_chest';
  chest.position.y = 0.14;
  torso.add(chest);

  const upperArmL = limb(torso, 'upperArmL', [0.2, 0.22, 0], 0.26, 0.045);
  const forearmL = limb(upperArmL, 'forearmL', [0, -0.31, 0], 0.24, 0.038);
  const upperArmR = limb(torso, 'upperArmR', [-0.2, 0.22, 0], 0.26, 0.045);
  const forearmR = limb(upperArmR, 'forearmR', [0, -0.31, 0], 0.24, 0.038);

  const thighL = limb(hips, 'thighL', [0.09, -0.05, 0], 0.36, 0.065);
  const shinL = limb(thighL, 'shinL', [0, -0.44, 0], 0.4, 0.05);
  const thighR = limb(hips, 'thighR', [-0.09, -0.05, 0], 0.36, 0.065);
  const shinR = limb(thighR, 'shinR', [0, -0.44, 0], 0.4, 0.05);

  return {
    root,
    joints: { hips, torso, upperArmL, forearmL, upperArmR, forearmR, thighL, shinL, thighR, shinR },
  };
}

const EASE = [0, 0.5, 1]; // keyframe times: start, mid, end

function track(name: string, times: number[], values: number[]): VectorKeyframeTrack {
  return new VectorKeyframeTrack(name, times, values);
}

function rotTrack(joint: string, x: number[], y: number[] = x.map(() => 0), z: number[] = x.map(() => 0)): VectorKeyframeTrack[] {
  const t = EASE;
  return [
    track(`${joint}.rotation`, t, [x[0], y[0], z[0], x[1], y[1], z[1], x[2], y[2], z[2]]),
  ];
}

/**
 * Distinct clip per movement category (NOT one generic animation):
 * - press:  elbow extension with arms forward (bench/overhead press)
 * - pull:   body rises while arms drive down (pull-up/row pattern)
 * - squat:  hips drop and rise, knees flex (squat/lunge)
 * - hinge:  torso folds over fixed hips (deadlift/RDL)
 * - curl:   forearm flexion (biceps/hammer curls)
 * - core:   trunk flexion (crunch/plank variation)
 * - raise:  arm abduction (lateral/rear delt raises)
 */
export function buildExerciseClip(category: ExerciseCategory, name = 'demo'): AnimationClip {
  const tracks: VectorKeyframeTrack[] = [];
  const dur = 2;

  switch (category) {
    case 'press':
      tracks.push(...rotTrack('upperArmL', [-1.5, -1.5, -1.5]));
      tracks.push(...rotTrack('upperArmR', [-1.5, -1.5, -1.5]));
      tracks.push(...rotTrack('forearmL', [1.5, 0.05, 1.5]));
      tracks.push(...rotTrack('forearmR', [1.5, 0.05, 1.5]));
      break;
    case 'pull':
      tracks.push(
        track('hips.position', EASE, [0, 0.95, 0, 0, 1.2, 0, 0, 0.95, 0]),
      );
      tracks.push(...rotTrack('upperArmL', [-3.0, -2.7, -3.0]));
      tracks.push(...rotTrack('upperArmR', [-3.0, -2.7, -3.0]));
      break;
    case 'squat':
      tracks.push(
        track('hips.position', EASE, [0, 0.95, 0, 0, 0.62, 0, 0, 0.95, 0]),
      );
      tracks.push(...rotTrack('thighL', [0, 1.0, 0]));
      tracks.push(...rotTrack('thighR', [0, 1.0, 0]));
      tracks.push(...rotTrack('shinL', [0, -1.7, 0]));
      tracks.push(...rotTrack('shinR', [0, -1.7, 0]));
      tracks.push(...rotTrack('torso', [0, 0.35, 0]));
      break;
    case 'hinge':
      tracks.push(...rotTrack('torso', [0, 1.15, 0]));
      tracks.push(...rotTrack('thighL', [0, -0.25, 0]));
      tracks.push(...rotTrack('thighR', [0, -0.25, 0]));
      tracks.push(
        track('hips.position', EASE, [0, 0.95, 0, 0, 0.9, 0, 0, 0.95, 0]),
      );
      break;
    case 'curl':
      tracks.push(...rotTrack('upperArmL', [0, 0, 0]));
      tracks.push(...rotTrack('upperArmR', [0, 0, 0]));
      tracks.push(...rotTrack('forearmL', [0.1, 2.4, 0.1]));
      tracks.push(...rotTrack('forearmR', [0.1, 2.4, 0.1]));
      break;
    case 'core':
      tracks.push(...rotTrack('torso', [0, 0.9, 0]));
      tracks.push(
        track('hips.position', EASE, [0, 0.95, 0, 0, 0.93, 0, 0, 0.95, 0]),
      );
      break;
    case 'raise':
      tracks.push(...rotTrack('upperArmL', [0, 0, 0], [0, 0, 0], [0, 1.5, 0]));
      tracks.push(...rotTrack('upperArmR', [0, 0, 0], [0, 0, 0], [0, -1.5, 0]));
      break;
  }

  return new AnimationClip(name, dur, tracks);
}

/** Map an exercise slug/category hint from the backend to a clip category. */
export function categoryForExercise(slug: string, explicit?: ExerciseCategory): ExerciseCategory {
  if (explicit) return explicit;
  const s = slug.toLowerCase();
  if (/(curl|preacher)/.test(s)) return 'curl';
  if (/(squat|lunge|leg-press|split)/.test(s)) return 'squat';
  if (/(deadlift|rdl|hip-thrust|good-morning|hinge)/.test(s)) return 'hinge';
  if (/(pull-up|chin|row|pulldown|face-pull)/.test(s)) return 'pull';
  if (/(press|push|dip|bench)/.test(s)) return 'press';
  if (/(raise|lateral|fly|rear-delt)/.test(s)) return 'raise';
  if (/(crunch|plank|twist|ab|core|sit-up)/.test(s)) return 'core';
  return 'press';
}
