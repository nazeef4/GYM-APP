# Design System

Source of truth: `docs/UI_UX_GUIDELINES.md` (principles) + this reference
(tokens/components). Code mirrors: `mobile/lib/design/` (Flutter) and
`admin/tailwind.config.ts` (web).

## Tokens (dark-first, light theme derived)

| Token | Value | Usage |
|---|---|---|
| `ink` | `#0A0C10` | app background |
| `surface` | `#141821` | cards, sheets |
| `surfaceAlt` | `#1C2230` | inputs, chips |
| `brand` | `#4F8CFF` | primary action, selection |
| `brandSoft` | `rgba(79,140,255,.16)` | highlights, badges |
| `accent` | `#22D3A6` | success, premium |
| `danger` | `#EF4444` | destructive, errors |
| `warning` | `#F5A524` | caution, PRO tags |
| `textPrimary` | `#F4F7FB` | primary text |
| `textSecondary` | `#9AA6BD` | supporting text |
| `divider` | `rgba(255,255,255,.08)` | separators |
| `scrim` | `rgba(0,0,0,.6)` | modals |

Radii: sm 8 / md 12 / lg 16 / pill 999. Spacing: 4-pt scale (4/8/12/16/24/32).
Type scale: 12 caption · 14 body · 16 title · 20 section · 24 hero
(`fontFeatures: [tabularFigures]` for stats).

## Components (`mobile/lib/design/widgets.dart`)

| Component | Notes |
|---|---|
| `PrimaryButton` | ≥48 h, busy spinner, disabled 40% |
| `SecondaryButton` / `TextButton` | outlined / ghost |
| `AppCard` | surface + radius-lg, optional onTap |
| `AppChip` | selectable; brandSoft when selected |
| `AppBadge` | status colors + text (never color-only) |
| `AppTextField` | label + error slot, 56 h |
| `MetricTile` | big number + caption (dashboard/stats) |
| `SectionHeader` | title + optional action |
| `AsyncView<T>` | loading / error / empty / data — one pattern app-wide |
| `EmptyState` | icon + title + action (never a blank screen) |
| `SkeletonBox` | shimmer placeholder (respects reduced motion) |

## States (every screen)

loading → skeleton; error → retry with message; empty → EmptyState with a
primary action; success → optimistic where safe. Tests:
`mobile/test/design_system_test.dart` (rendering + contrast).

## Iconography

Material Symbols, 24 px default, 20 for inline, `stroke` weight 200 for nav.
Anatomy uses numbered muscle chips instead of bespoke icons (legibility).

## Motion

- Standard curve `easeOutCubic`, 150–250 ms.
- Page transitions: shared-axis (fade + 8 px rise), not slide-spam.
- Skeleton pulse 1.2 s; disabled under reduced motion.

## Admin web

Same palette via Tailwind (`bg-ink`, `bg-surface`, `text-brand`…). Tables:
44 px rows, sticky headers, mono for IDs. Buttons mirror mobile hierarchy
(brand primary, ghost secondary, danger for suspend).

## Governance

- Token changes: PR touching `app_theme.dart` + this doc + contrast test.
- New components: add to widgets.dart + a render test before first use.
- No one-off colors in features — import tokens only (lint: custom rule P1).
