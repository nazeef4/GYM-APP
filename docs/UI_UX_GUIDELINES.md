# UI/UX Guidelines & Design System — FlexAnatomy

Dark-mode-first, premium fitness-tech aesthetic. Every component below is implemented in `mobile/lib/design/` — **spec and code are kept in sync**; this document is the source of intent.

---

## 1. Design tokens

| Token | Dark (default) | Light | Usage |
|---|---|---|---|
| `bg` | `#0A0C10` | `#F7F8FA` | screen background |
| `surface` | `#141821` | `#FFFFFF` | cards, sheets |
| `surfaceAlt` | `#1C2230` | `#EEF1F5` | inputs, chips |
| `primary` | `#4F8CFF` | `#2F6BEB` | primary actions, links |
| `accent` | `#22D3A6` | `#0EA884` | success, muscle highlight (secondary) |
| `muscleActive` | `#FF5C7A` | `#E11D48` | selected 3D muscle tint |
| `warning` | `#F5A524` | `#B45309` | rest timer, cautions |
| `danger` | `#EF4444` | `#DC2626` | destructive |
| `textPrimary` | `#F2F4F8` | `#12151C` | headings/body |
| `textSecondary` | `#98A2B3` | `#667085` | meta text |
| `textMuted` | `#5C6675` | `#98A2B3` | placeholders |

- Contrast: body text ≥ 4.5:1, large text/UI ≥ 3:1 in **both** themes (verified with a contrast unit test over all token pairs).
- Typography: **Inter** (UI) + **Space Grotesk** (display/numbers). Scale: 12/14/16/18/22/28/34.
- Radii: sm 10 · md 14 · lg 20 · pill 999. Spacing grid: 4-pt (4/8/12/16/24/32).
- Motion: `easeOutCubic` 180–280 ms; muscle highlight pulse 600 ms; skeleton shimmer 1.2 s; all motion respects `reduceMotion`.

## 2. Component inventory (all functional, no placeholders)

| Component | States | Notes |
|---|---|---|
| `AppButton` | primary / secondary / ghost / destructive · loading · disabled | min 48 dp hit target, haptic on tap |
| `AppCard` | default · pressed · selected | used by exercise cards, plan cards |
| `AppTextField` | focus · error · obscured · with label/hint | validation messages inline |
| `Nav` | bottom tabs (Home, Anatomy, Workouts, Library, Profile) · stack pushes | GoRouter paths |
| `ExerciseCard` | default · favorite · locked(premium) | thumbnail, muscles, equipment, difficulty chip |
| `MuscleChip` | unselected · primary · secondary | legend for muscle lists |
| `Skeleton` | shimmer list/card/detail | shown on every async load > 250 ms |
| `EmptyState` | illustration + title + CTA | every list has one |
| `ErrorState` | message + retry | wired to repository errors |
| `PaywallSheet` | offerings · purchase · restore · terms | premium gating entry point |
| `Dialog` | confirm · destructive confirm · info | gap ≥ 8 dp, dismissible rules documented |
| `Toast` | success/error/info | above bottom nav, 3 s |
| `AppChart` | line/bar/streak heatmap | progress dashboard, no false-precision axes |
| `ProgressRing` | determinate/indeterminate | goal completion |
| `RestTimer` | running/paused/done | warning color last 5 s, haptic at 0 |

## 3. Screen rules
- Every async surface implements **loading (skeleton) → content | empty → error+retry**.
- Navigation: max 2 taps to any core feature from home. Back always returns to prior context; modals explain dismissal.
- 3D screens: overlay legend, reset-camera FAB, tap-vs-drag disambiguation (10 dp / 180 ms threshold), always-visible non-3D fallback link.
- Premium: locked items show a subtle lock badge; tapping opens the paywall **never** a dead end. Purchase feedback < 200 ms optimistic UI with server reconcile.
- Haptics: selection tick (light), set completed (medium), PR (success), errors (heavy) — toggleable in settings.
- Accessibility: Semantics labels on all controls incl. 3D overlays ("Biceps brachii, double tap for exercises"), dynamic type to 200%, focus order follows visual order.

## 4. User journeys (primary)
1. **First run:** Splash → auth (or guest) → onboarding (6 steps, skippable sensitive fields) → Home with guided "Explore your anatomy" card.
2. **Anatomy → exercise:** Anatomy tab → rotate → tap muscle → bottom sheet (name, description, primary/secondary legend) → "12 exercises" → library filtered → detail → favorite / start tutorial / add to workout.
3. **Train:** Workouts → plan → Start → per-set log (reps/weight, prev-compare) → rest timer → finish → summary → appears in history + dashboard updates.
4. **Upgrade:** hit locked feature → paywall → purchase → entitlement sync → unlock within 2 s (server-verified).

## 5. Brand
Wordmark "FlexAnatomy", mark = stylized anatomical torso silhouette in `primary`. Voice: precise, encouraging, clinical-but-warm. Copy rules: no medical claims, no shame-based messaging, SI + imperial units both selectable.
