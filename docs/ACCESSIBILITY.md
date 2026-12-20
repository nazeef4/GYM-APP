# Accessibility (WCAG 2.2 AA target)

## Standards

- Mobile: WCAG 2.2 AA + platform semantics (TalkBack / VoiceOver).
- Admin web: WCAG 2.2 AA (semantic HTML, focus order, contrast).
- Target: no AA failures on core flows (auth, library, workout, paywall).

## Contrast (verified by `design_system_test.dart`)

| Pair | Ratio | AA (normal text) |
|---|---|---|
| ink bg `#0A0C10` + `#F4F7FB` | ≥ 7:1 | ✅ AAA |
| ink + `#9AA6BD` (secondary) | ≥ 4.5:1 | ✅ |
| brand `#4F8CFF` on ink | ≥ 4.5:1 | ✅ |
| danger `#EF4444`, accent `#22D3A6`, warning `#F5A524` on ink | ≥ 4.5:1 | ✅ |

Any token change must keep `testContrastRatio` assertions green — the test
fails the build otherwise.

## Non-color communication

- Status never conveyed by color alone: chips pair color + label
  (e.g. `PUBLISHED` badge text, `PRO` tag).
- Errors: icon/text + `role="alert"` semantics on forms.

## Touch & motor

- Minimum touch target 44×44 dp (FAB 56, list rows ≥ 56, buttons ≥ 48 height).
- Destructive actions: ≥ 8 px apart or confirmation dialogs (delete account,
  suspend user).
- Switch control: all actions reachable in focus order; no custom gestures
  required for core flows (anatomy has button alternatives for camera).

## Screen readers

- All icon-only buttons carry `Semantics(button: true, label: …)`
  (camera presets, favorite, reorder).
- Exercise cards: name + difficulty announced as one node.
- WebView canvas: mirrored accessible description (`anatomy_screen`
  semantics: selected muscle + instruction hint).
- Live regions for async states (`AsyncView` exposes loading/error labels).

## Motion & cognition

- Animations respect `MediaQuery.disableAnimations` (reduced motion) —
  tutorial playback falls back to step text.
- Reading level: instructions at ≤ grade 8; safety notes bolded.
- Onboarding skippable; no time-limited inputs.

## Known gaps (P1/P2)

- Full TalkBack pass on every screen → P1 (manual audit checklist below).
- Admin keyboard-only audit → P1 before GA.
- Localization-ready layouts (no hardcoded widths in copy-bearing widgets).

## Manual audit checklist (release gate)

1. [ ] TalkBack: login → home → library → detail → tutorial → start/finish workout
2. [ ] TalkBack: paywall purchase flow readable end-to-end
3. [ ] VoiceOver iOS: same path
4. [ ] Admin: tab order login → nav → tables → actions; visible focus ring
5. [ ] Text scale 200%: no clipping on auth, paywall, profile
6. [ ] Reduced motion on: no auto-playing animation loops
