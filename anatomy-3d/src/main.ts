// ============================================================================
// Entry point — wires the FlexBridge to the AnatomyScene inside the managed
// WebView. No secrets, no arbitrary JS evaluation, CSP-restricted document.
// ============================================================================
import { FlexBridge } from './bridge/bridge';
import type { FlutterCommand, JsEvent } from './bridge/protocol';
import { AnatomyScene } from './scenes/anatomyScene';
import { chooseTier, detectWebgl2, readDeviceProfile, shouldFallback } from './quality/qualityManager';

declare global {
  interface Window {
    /** Flutter → JS: called via runJavaScript with a JSON string. */
    __flexReceive?: (raw: string) => void;
    /** JS → Flutter: JavaScriptChannel('FlexAnatomyBridge').postMessage */
    FlexAnatomyBridge?: { postMessage(json: string): void };
  }
}

const viewport = document.getElementById('viewport');
const fallbackEl = document.getElementById('fallback');

function showFallback(reason: string): void {
  if (fallbackEl) {
    fallbackEl.style.display = 'flex';
    fallbackEl.style.flexDirection = 'column';
    fallbackEl.style.justifyContent = 'center';
    fallbackEl.textContent =
      'Interactive 3D is unavailable on this device. ' + reason + ' — showing the muscle atlas instead.';
  }
  if (viewport) viewport.style.display = 'none';
}

const emit = (event: JsEvent): void => {
  try {
    window.FlexAnatomyBridge?.postMessage(JSON.stringify(event));
  } catch {
    /* bridge must never crash the renderer */
  }
};

// ------------------------------------------------------- capability gate ---
const profile = readDeviceProfile(navigator);
const fallbackCheck = shouldFallback(profile);

if (fallbackCheck.fallback) {
  showFallback(fallbackCheck.reason === 'webgl_unavailable' ? 'WebGL2 not supported' : 'Device memory too low');
  emit({ type: 'fallback', reason: fallbackCheck.reason });
  emit({ type: 'error', code: 'webgl_unavailable', message: fallbackCheck.reason });
} else if (!viewport) {
  emit({ type: 'error', code: 'model_load_failed', message: 'missing viewport element' });
} else {
  boot(vaultViewport(viewport));
}

function vaultViewport(el: HTMLElement): HTMLElement {
  return el;
}

function boot(container: HTMLElement): void {
  let scene: AnatomyScene | null = null;

  const handle = async (command: FlutterCommand): Promise<void> => {
    if (!scene) {
      if (command.type !== 'init') return;
      // ---------------------------------------------------------- init ----
      const tier = command.quality ?? chooseTier(profile);
      scene = new AnatomyScene({ container, emit });
      scene.init(command.manifest, tier);
      await scene.loadAnatomyModel(command.glbUrl);
      emit({
        type: 'bridgeReady',
        version: '1.0',
        webgl2: detectWebgl2(),
        quality: tier,
      });
      bridge.markReady();
      return;
    }

    switch (command.type) {
      case 'init':
        return; // already initialised
      case 'selectMuscle':
        scene.selectMuscle(command.muscleId, command.additive ?? false);
        return;
      case 'clearSelection':
        scene.clearSelection();
        return;
      case 'setMultiSelect':
        scene.setMultiSelect(command.enabled);
        return;
      case 'setView':
        scene.setView(command.view);
        return;
      case 'resetCamera':
        scene.resetCamera();
        return;
      case 'loadExerciseModel':
        await scene.loadExerciseModel(command.url, command.clip, command.category);
        return;
      case 'playExercise':
        scene.play();
        return;
      case 'pauseExercise':
        scene.pause();
        return;
      case 'replayExercise':
        scene.replay();
        return;
      case 'setSpeed':
        scene.setSpeed(command.speed);
        return;
      case 'setCameraPreset':
        scene.setCameraPreset(command.preset);
        return;
      case 'setQuality':
        scene.setQuality(command.tier);
        return;
    }
  };

  const bridge = new FlexBridge(
    {
      post: (json) => {
        try {
          window.FlexAnatomyBridge?.postMessage(json);
        } catch {
          /* ignore */
        }
      },
    },
    handle,
  );

  // primary channel: direct call from Flutter runJavaScript
  window.__flexReceive = (raw: string) => bridge.receiveFromFlutter(raw);

  // defense-in-depth: any DOM postMessage traffic must come from a trusted origin
  window.addEventListener('message', (event) => {
    const trusted =
      event.origin === '' ||
      event.origin === 'https://appassets.androidplatform.net' ||
      event.origin.startsWith('http://localhost');
    if (!trusted) {
      emit({ type: 'error', code: 'invalid_command', message: 'untrusted origin rejected' });
      return;
    }
    if (typeof event.data === 'string' && event.data.includes('"type"')) {
      bridge.receiveFromFlutter(event.data);
    }
  });

  // let Flutter know the page loaded (init may arrive later)
  emit({ type: 'bridgeReady', version: '1.0', webgl2: true, quality: chooseTier(profile) });
}
