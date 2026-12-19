import { describe, expect, it } from 'vitest';
import { AnimationClip, AnimationMixer, Object3D, VectorKeyframeTrack } from 'three';
import { AnimationPlayer } from '../src/animation/player';

/** Build a 2-second clip moving the root up and back down. */
function testClip(): AnimationClip {
  return new AnimationClip('squat', 2, [
    new VectorKeyframeTrack('.position', [0, 1, 2], [0, 0, 0, 0, -0.3, 0, 0, 0, 0]),
  ]);
}

function harness() {
  const root = new Object3D();
  const player = new AnimationPlayer();
  player.load(root, testClip());
  return { root, player };
}

describe('AnimationPlayer state machine', () => {
  it('starts idle', () => {
    const { player } = harness();
    expect(player.getState()).toBe('idle');
    expect(player.snapshot()).toMatchObject({ state: 'idle', clip: 'squat', duration: 2 });
  });

  it('play → playing and advances time on update', () => {
    const { player } = harness();
    player.play();
    expect(player.getState()).toBe('playing');
    player.update(0.5);
    expect(player.snapshot().time).toBeCloseTo(0.5, 2);
  });

  it('pause freezes time; play resumes', () => {
    const { player } = harness();
    player.play();
    player.update(0.4);
    player.pause();
    expect(player.getState()).toBe('paused');
    player.update(1);
    expect(player.snapshot().time).toBeCloseTo(0.4, 2);
    player.play();
    player.update(0.2);
    expect(player.snapshot().time).toBeCloseTo(0.6, 2);
  });

  it('replay resets to the beginning while staying in play state', () => {
    const { player } = harness();
    player.play();
    player.update(1.5);
    player.replay();
    expect(player.getState()).toBe('playing');
    expect(player.snapshot().time).toBeCloseTo(0, 2);
  });

  it('setSpeed changes playback rate within bounds', () => {
    const { player } = harness();
    player.setSpeed(0.5); // slow motion
    player.play();
    player.update(1);
    expect(player.snapshot().time).toBeCloseTo(0.5, 2);
    expect(player.getSpeed()).toBe(0.5);
  });

  it('ignores out-of-range speeds', () => {
    const { player } = harness();
    player.setSpeed(10);
    expect(player.getSpeed()).toBe(1);
    player.setSpeed(0.01);
    expect(player.getSpeed()).toBe(1);
  });

  it('loops seamlessly: time wraps after duration', () => {
    const { player } = harness();
    player.play();
    player.update(2.5);
    expect(player.snapshot().time).toBeCloseTo(0.5, 2);
  });

  it('stop returns to idle and clears clip', () => {
    const { player } = harness();
    player.play();
    player.stop();
    expect(player.getState()).toBe('idle');
    expect(player.snapshot().duration).toBe(0);
  });

  it('is headless-safe (no WebGL needed for the mixer)', () => {
    const { player, root } = harness();
    player.play();
    player.update(0.1);
    expect(root.position).toBeDefined();
  });
});

describe('AnimationMixer integration', () => {
  it('clip loads onto a fresh mixer per player', () => {
    const a = new AnimationPlayer();
    const b = new AnimationPlayer();
    a.load(new Object3D(), testClip());
    b.load(new Object3D(), testClip());
    a.play();
    expect(b.getState()).toBe('idle');
  });
  it('AnimationMixer is importable headless', () => {
    expect(typeof AnimationMixer).toBe('function');
  });
});
