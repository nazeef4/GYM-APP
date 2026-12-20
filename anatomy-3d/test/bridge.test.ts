import { describe, expect, it } from 'vitest';
import { FlexBridge } from '../src/bridge/bridge';
import type { FlutterCommand, JsEvent } from '../src/bridge/protocol';

const manifest = {
  assetKey: 'anatomy_v1',
  muscles: [{ muscleId: 'biceps-brachii', meshNames: ['muscle_biceps-brachii_l'] }],
};

function harness() {
  const posted: string[] = [];
  const handled: FlutterCommand[] = [];
  const bridge = new FlexBridge({ post: (j) => posted.push(j) }, (c) => {
    handled.push(c);
  });
  return { posted, handled, bridge };
}

describe('FlexBridge', () => {
  it('queues non-init commands until ready, then flushes them in order', () => {
    const { handled, bridge } = harness();
    bridge.receiveFromFlutter(JSON.stringify({ type: 'selectMuscle', muscleId: 'a' }));
    bridge.receiveFromFlutter(JSON.stringify({ type: 'setView', view: 'back' }));
    expect(handled).toHaveLength(0);
    expect(bridge.isReady()).toBe(false);

    bridge.receiveFromFlutter(JSON.stringify({ type: 'init', manifest }));
    bridge.markReady();
    expect(handled.map((c) => c.type)).toEqual(['init', 'selectMuscle', 'setView']);
    expect(bridge.isReady()).toBe(true);
  });

  it('emits an error event for invalid commands instead of throwing', () => {
    const { posted, bridge } = harness();
    bridge.markReady();
    bridge.receiveFromFlutter(JSON.stringify({ type: 'hack', payload: 1 }));
    expect(posted).toHaveLength(1);
    const ev = JSON.parse(posted[0]) as JsEvent;
    expect(ev.type).toBe('error');
    if (ev.type === 'error') expect(ev.code).toBe('invalid_command');
  });

  it('emits payload_too_large for oversized invalid input without crashing', () => {
    const { posted, bridge } = harness();
    bridge.markReady();
    bridge.receiveFromFlutter(JSON.stringify({ type: 'selectMuscle', muscleId: 'a'.repeat(9000) }));
    expect(JSON.parse(posted[0]).type).toBe('error');
  });

  it('surfaces handler exceptions as error events', async () => {
    const posted: string[] = [];
    const bridge = new FlexBridge(
      { post: (j) => posted.push(j) },
      () => {
        throw new Error('scene exploded');
      },
    );
    bridge.markReady();
    bridge.receiveFromFlutter(JSON.stringify({ type: 'resetCamera' }));
    await new Promise((r) => setTimeout(r, 0));
    expect(JSON.parse(posted[0])).toMatchObject({ type: 'error', message: 'scene exploded' });
  });

  it('does not deliver commands before init other than init itself', () => {
    const { handled, bridge } = harness();
    bridge.receiveFromFlutter(JSON.stringify({ type: 'clearSelection' }));
    expect(handled).toHaveLength(0);
    bridge.receiveFromFlutter(JSON.stringify({ type: 'init', manifest }));
    expect(handled).toHaveLength(1);
  });
});
