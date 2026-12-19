# ADR-0006: Hand-written DTOs + sqflite instead of Freezed + Drift

**Status:** Accepted (2026-12-19) · **Related:** PRD assumption A-015

## Context
The master prompt listed Freezed and Drift. The build environment has no
Flutter SDK (pub.dev blocked), so `build_runner` codegen for Freezed cannot be
run or verified here, and a Drift schema would be unverifiable without its
generator. Shipping unverifiable generated-code wiring would violate the
"never claim untested work" rule.

## Decision
- **DTOs:** hand-written immutable classes with `equatable`, explicit
  `fromJson`/`toJson`/`copyWith` — same external behavior as Freezed, zero
  codegen, round-trip tested in `test/models_test.dart`.
- **Local cache:** `sqflite` (small raw-SQL surface) for favorites,
  recently-viewed, offline drafts. Isolated behind `LocalCache`, so a future
  Drift migration touches one file.

## Consequences
+ Verifiable without codegen; transparent serialization; CI-friendly.
− More boilerplate per DTO; no pattern-matching sugar.
− Drift type-safe queries unavailable (revisit when SDK access exists).
