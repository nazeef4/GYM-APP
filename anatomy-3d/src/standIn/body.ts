// ============================================================================
// Stand-in anatomy body — procedurally built humanoid with one selectable
// mesh (or mesh pair) per muscle, named exactly per the muscle_mesh_mappings
// contract. This is the development/MVP stand-in (PRD assumption #2); the
// production Blender GLB is loaded via `init.glbUrl` and uses the same names.
// ============================================================================
import {
  BoxGeometry,
  CapsuleGeometry,
  Color,
  Group,
  Mesh,
  MeshStandardMaterial,
  SphereGeometry,
} from 'three';

type Kind = 'paired' | 'bilateral' | 'midline';

interface MuscleSpec {
  slug: string;
  kind: Kind;
  /** center position (magnitude of x for paired/bilateral) */
  pos: [number, number, number];
  /** ellipsoid radii */
  size: [number, number, number];
}

/** Paired slugs match the seed's muscle_mesh_mappings pairing rule. */
const MUSCLES: MuscleSpec[] = [
  { slug: 'pectoralis-major', kind: 'paired', pos: [0.09, 1.33, 0.075], size: [0.085, 0.075, 0.05] },
  { slug: 'pectoralis-minor', kind: 'paired', pos: [0.075, 1.41, 0.065], size: [0.06, 0.05, 0.04] },
  { slug: 'anterior-deltoid', kind: 'paired', pos: [0.215, 1.4, 0.035], size: [0.055, 0.06, 0.05] },
  { slug: 'lateral-deltoid', kind: 'paired', pos: [0.245, 1.41, 0], size: [0.05, 0.06, 0.055] },
  { slug: 'posterior-deltoid', kind: 'paired', pos: [0.215, 1.4, -0.035], size: [0.055, 0.06, 0.05] },
  { slug: 'biceps-brachii', kind: 'paired', pos: [0.235, 1.25, 0.04], size: [0.045, 0.1, 0.045] },
  { slug: 'triceps-brachii', kind: 'paired', pos: [0.235, 1.25, -0.04], size: [0.045, 0.11, 0.045] },
  { slug: 'brachialis', kind: 'paired', pos: [0.24, 1.16, 0.03], size: [0.04, 0.06, 0.04] },
  { slug: 'forearm-flexors', kind: 'bilateral', pos: [0.235, 1.0, 0.032], size: [0.04, 0.11, 0.04] },
  { slug: 'forearm-extensors', kind: 'bilateral', pos: [0.235, 1.0, -0.032], size: [0.04, 0.11, 0.04] },
  { slug: 'rectus-abdominis', kind: 'midline', pos: [0, 1.1, 0.088], size: [0.075, 0.15, 0.04] },
  { slug: 'external-obliques', kind: 'bilateral', pos: [0.145, 1.1, 0.02], size: [0.05, 0.13, 0.075] },
  { slug: 'internal-obliques', kind: 'bilateral', pos: [0.13, 1.05, 0.045], size: [0.045, 0.1, 0.06] },
  { slug: 'transverse-abdominis', kind: 'midline', pos: [0, 1.02, 0.082], size: [0.1, 0.08, 0.035] },
  { slug: 'latissimus-dorsi', kind: 'paired', pos: [0.115, 1.24, -0.075], size: [0.08, 0.16, 0.05] },
  { slug: 'trapezius', kind: 'midline', pos: [0, 1.4, -0.065], size: [0.15, 0.1, 0.045] },
  { slug: 'rhomboids', kind: 'midline', pos: [0, 1.31, -0.085], size: [0.09, 0.06, 0.03] },
  { slug: 'erector-spinae', kind: 'midline', pos: [0, 1.15, -0.078], size: [0.06, 0.16, 0.035] },
  { slug: 'gluteus-maximus', kind: 'bilateral', pos: [0.09, 0.94, -0.085], size: [0.08, 0.085, 0.06] },
  { slug: 'gluteus-medius', kind: 'bilateral', pos: [0.145, 1.0, -0.035], size: [0.05, 0.07, 0.06] },
  { slug: 'quadriceps', kind: 'paired', pos: [0.105, 0.74, 0.05], size: [0.075, 0.18, 0.06] },
  { slug: 'hamstrings', kind: 'paired', pos: [0.105, 0.73, -0.05], size: [0.07, 0.17, 0.055] },
  { slug: 'adductors', kind: 'bilateral', pos: [0.045, 0.75, 0], size: [0.04, 0.16, 0.06] },
  { slug: 'abductors', kind: 'bilateral', pos: [0.165, 0.76, 0], size: [0.045, 0.16, 0.06] },
  { slug: 'gastrocnemius', kind: 'paired', pos: [0.105, 0.36, -0.045], size: [0.06, 0.12, 0.05] },
  { slug: 'soleus', kind: 'paired', pos: [0.105, 0.2, -0.035], size: [0.05, 0.09, 0.04] },
];

const BASE_COLOR = new Color('#262d3a');
const MUSCLE_COLOR = new Color('#6b7a90');

function ellipsoid(name: string, pos: [number, number, number], size: [number, number, number], material: MeshStandardMaterial): Mesh {
  const geo = new SphereGeometry(1, 24, 18);
  const mesh = new Mesh(geo, material);
  mesh.name = name;
  mesh.position.set(pos[0], pos[1], pos[2]);
  mesh.scale.set(size[0], size[1], size[2]);
  return mesh;
}

function capsule(r: number, len: number, pos: [number, number, number], material: MeshStandardMaterial, name: string): Mesh {
  const mesh = new Mesh(new CapsuleGeometry(r, len, 6, 12), material);
  mesh.name = name;
  mesh.position.set(pos[0], pos[1], pos[2]);
  return mesh;
}

/**
 * Build the stand-in figure. Every muscle mesh is named with the
 * `muscle_<slug>[_l|_r]` contract from muscle_mesh_mappings.
 */
export function buildStandInBody(): Group {
  const group = new Group();
  group.name = 'standInBody';

  const baseMat = new MeshStandardMaterial({ color: BASE_COLOR, roughness: 0.75, metalness: 0.05 });
  const muscleMat = new MeshStandardMaterial({ color: MUSCLE_COLOR, roughness: 0.6, metalness: 0.05 });

  // --- base figure ---------------------------------------------------------
  const head = new Mesh(new SphereGeometry(0.11, 24, 18), baseMat);
  head.name = 'base_head';
  head.position.set(0, 1.63, 0);
  group.add(head);
  group.add(capsule(0.045, 0.08, [0, 1.5, 0], baseMat, 'base_neck'));

  const torso = new Mesh(new SphereGeometry(1, 24, 18), baseMat);
  torso.name = 'base_torso';
  torso.position.set(0, 1.23, 0);
  torso.scale.set(0.19, 0.235, 0.115);
  group.add(torso);

  const pelvis = new Mesh(new SphereGeometry(1, 24, 18), baseMat);
  pelvis.name = 'base_pelvis';
  pelvis.position.set(0, 0.97, 0);
  pelvis.scale.set(0.155, 0.12, 0.1);
  group.add(pelvis);

  for (const side of [1, -1]) {
    const s = side > 0 ? 'l' : 'r';
    group.add(capsule(0.045, 0.26, [side * 0.235, 1.28, 0], baseMat, `base_upperArm_${s}`));
    group.add(capsule(0.038, 0.24, [side * 0.235, 1.0, 0], baseMat, `base_forearm_${s}`));
    const hand = new Mesh(new BoxGeometry(0.06, 0.1, 0.04), baseMat);
    hand.name = `base_hand_${s}`;
    hand.position.set(side * 0.235, 0.84, 0);
    group.add(hand);
    group.add(capsule(0.07, 0.36, [side * 0.1, 0.74, 0], baseMat, `base_thigh_${s}`));
    group.add(capsule(0.05, 0.4, [side * 0.1, 0.33, 0], baseMat, `base_shin_${s}`));
    const foot = new Mesh(new BoxGeometry(0.09, 0.06, 0.2), baseMat);
    foot.name = `base_foot_${s}`;
    foot.position.set(side * 0.1, 0.05, 0.045);
    group.add(foot);
  }

  // --- muscles -------------------------------------------------------------
  for (const spec of MUSCLES) {
    const [x, y, z] = spec.pos;
    if (spec.kind === 'paired') {
      // person's left (+x when facing the camera) gets the _l suffix
      group.add(ellipsoid(`muscle_${spec.slug}_l`, [x, y, z], spec.size, muscleMat));
      group.add(ellipsoid(`muscle_${spec.slug}_r`, [-x, y, z], spec.size, muscleMat));
    } else if (spec.kind === 'bilateral') {
      // two visual pieces sharing ONE mesh name (one muscle, both sides)
      group.add(ellipsoid(`muscle_${spec.slug}`, [x, y, z], spec.size, muscleMat));
      group.add(ellipsoid(`muscle_${spec.slug}`, [-x, y, z], spec.size, muscleMat));
    } else {
      group.add(ellipsoid(`muscle_${spec.slug}`, [0, y, z], spec.size, muscleMat));
    }
  }

  return group;
}

/** Number of muscle specs (for parity tests with the DB seed). */
export const STAND_IN_MUSCLE_COUNT = MUSCLES.length;
export const STAND_IN_SLUGS = MUSCLES.map((m) => m.slug);
