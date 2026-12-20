// Cross-artifact parity: the 3D stand-in model must cover exactly the muscle
// slugs seeded into the database (muscle_mesh_mappings ↔ body.ts contract).
import { readFileSync } from 'node:fs';
import { fileURLToPath } from 'node:url';
import { dirname, join } from 'node:path';
import { describe, expect, it } from 'vitest';
import { STAND_IN_SLUGS } from '../src/standIn/body';

const root = join(dirname(fileURLToPath(import.meta.url)), '..', '..');
const seed = readFileSync(join(root, 'supabase', 'seed.sql'), 'utf8');

/** Extract muscle slugs from the seed's muscles insert (26 rows in values). */
function seededMuscleSlugs(): string[] {
  const block = seed.match(/insert into public\.muscles[\s\S]*?from \(values([\s\S]*?)\) as x\(group_slug/);
  if (!block) throw new Error('could not locate muscles seed block');
  const slugs: string[] = [];
  const re = /\('([a-z-]+)','([a-z0-9-]+)','[^']*'/g;
  let m: RegExpExecArray | null;
  while ((m = re.exec(block[1])) !== null) slugs.push(m[2]);
  return slugs;
}

/** Mesh names the seed generates for paired vs unpaired muscles. */
function seededMeshNames(): Set<string> {
  const paired = new Set<string>([
    'anterior-deltoid', 'lateral-deltoid', 'posterior-deltoid', 'biceps-brachii', 'triceps-brachii',
    'brachialis', 'pectoralis-major', 'pectoralis-minor', 'latissimus-dorsi', 'quadriceps',
    'hamstrings', 'gastrocnemius', 'soleus',
  ]);
  const names = new Set<string>();
  for (const slug of seededMuscleSlugs()) {
    if (paired.has(slug)) {
      names.add(`muscle_${slug}_l`);
      names.add(`muscle_${slug}_r`);
    } else {
      names.add(`muscle_${slug}`);
    }
  }
  return names;
}

describe('stand-in body ↔ database seed parity', () => {
  it('covers every seeded muscle slug', () => {
    const seeded = seededMuscleSlugs();
    expect(seeded.length).toBe(26);
    const missing = seeded.filter((s) => !STAND_IN_SLUGS.includes(s));
    expect(missing).toEqual([]);
  });

  it('has no extra muscles beyond the seed', () => {
    const seeded = seededMuscleSlugs();
    const extra = STAND_IN_SLUGS.filter((s) => !seeded.includes(s));
    expect(extra).toEqual([]);
  });

  it('body.ts produces exactly the mesh names the seed maps', async () => {
    const { buildStandInBody } = await import('../src/standIn/body');
    const THREE = await import('three');
    const group = buildStandInBody();
    const names = new Set<string>();
    group.traverse((o) => {
      if (o instanceof THREE.Mesh && o.name.startsWith('muscle_')) names.add(o.name);
    });
    const expected = seededMeshNames();
    expect([...names].sort()).toEqual([...expected].sort());
  });
});
