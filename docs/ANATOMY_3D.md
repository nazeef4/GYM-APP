# 3D Anatomy Engine (anatomy-3d)

Vite + TypeScript + Three.js engine embedded in the Flutter app through a
validated WebView bridge. **Status: implemented, built, 56/56 tests green.**

## Architecture

```
Flutter (anatomy_screen)                     WebView (mobile/assets/web/anatomy)
├─ AnatomyBridge  ──── runJavaScript ──────▶  window.__flexReceive(json)
│   parseEvent: allow-list, ≤8 KB            FlexBridge → handlers
│   markReady(): flush queue                 main.ts
├─ AnatomyController (Riverpod)              ├─ init → renderer + pickers
└─ overlays: search, muscle sheet,           ├─ stand-in body (26 muscles)
   fallback atlas (no WebGL2)                ├─ animation player (7 clip cats)
                                             └─ quality manager (tiers)
◀────── postMessage(FlexAnatomyBridge) ──────┘
```

Contract: `docs/API_REFERENCE.md §Bridge`. Key rules:

- Payloads ≤ 8192 bytes; everything else → `payload_too_large`.
- Unknown command/event → rejected + `error` event (`invalid_command`).
- Slugs `^[a-z0-9_-]{1,80}$`; asset URLs `https://` only, no `..`.
- Origins: `https://appassets.androidplatform.net` (Android asset),
  `''` (iOS loadFlutterAsset), `http://localhost:5173` (dev).
- Pre-init commands queue in JS; Dart queues until `bridgeReady` (idempotent).
- `bridgeReady` may arrive twice (early emit + after `init`) — handlers are
  idempotent.

## Selection UX

- Tap only (≤10 px movement, ≤180 ms) selects; drag orbits camera.
- Single-select default; `setMultiSelect` toggles additive mode.
- Person's left = +x (facing camera); paired meshes end `_l` / `_r`.

## Quality tiers

| Tier | Trigger | Behavior |
|---|---|---|
| fallback | no WebGL2 | event → Flutter shows 2D SVG atlas |
| low | <2 GB RAM or ≤2 cores | dpr ≤1, no shadows |
| standard | default | balanced |
| high | ≥4 GB and ≥6 cores | effects budget, dpr ≤2 |

Renderer pauses on hidden tab; texture budget enforced before reload.

## Animation

- 7 procedural clip categories: `pull`, `push`, `squat`, `hinge`, `lunge`,
  `carry`, `core`. `categoryForExercise(slug)` maps exercise → category via
  regex (Dart mirror in `tutorial_screen._categoryForSlug` — keep in sync).
- Player: idle/playing/paused, speed 0.1–2.0 (slow-mo >1.0 is premium-gated
  in Flutter), seamless loop, headless-safe (tests).

## Asset authoring (production GLB)

1. Mesh node names **must** equal seed mappings (`muscle_mesh_mappings` /
   stand-in table): 26 slugs, 39 nodes (`muscle_biceps-brachii_l` etc.).
   `parity.test.ts` fails CI if body/seed drift.
2. Export GLB, place in `anatomy-3d/public/models/` (≤8 MB), reference via
   `requireAssetUrl` (https CDN or bundled path).
3. Run `tools/sync-web.sh` → commit `mobile/assets/web/anatomy/**`
   (CI enforces the sync).
4. Skeleton: single root, ≤40 bones, Y-up, meters; LODs optional (P1).

## Testing

- `anatomy-3d`: vitest — protocol validation, bridge queueing, quality
  decisions, player state machine, category mapping, parity.
- Flutter side: `bridge_codec_test.dart` (event allow-list, size cap).
- Manual: device matrix with/without WebGL2 (emulator without GPU → fallback).

## Known limitations

- Stand-in body is procedural (production GLB pending asset pipeline —
  assumption A-002). All interactions already target final mesh names.
- iOS `loadFlutterAsset` origin is `''` — included in allow-list; verify on
  device in QA (checklist item).
