# Notifications

## Channels

| Channel | Transport | Use |
|---|---|---|
| Push (device) | FCM (Android) / APNs (iOS) via `push_subscriptions` | workout reminders, streak nudges, subscription expiry |
| In-app | local read model (P1: `notifications` table) | tips, review requests |
| Email | store/auth transactional only (MVP) | auth flows, receipts (RevenueCat handles) |

**No marketing push without consent; no third-party notification vendors (MVP).**

## Preference model

`notification_preferences` (owner RLS):

| Column | Default | Controls |
|---|---|---|
| workout_reminders | true | scheduled training nudges |
| streak_nudges | true | inactivity (48 h) |
| subscription_alerts | true | expiry ≤ 72 h, renewal receipt |
| product_updates | false | feature announcements |
| quiet_hours_start / end | 22:00 / 08:00 local | suppress all except critical |

Rendered in `profile_screen` (Profile → Notifications, saved through
`profile_repository.updateNotificationPrefs`).

## Scheduling (MVP: server-side)

- Reminder engine: scheduled edge function (pg_cron) reads
  `profiles.timezone` + plan schedule → sends via FCM/APNs; respects quiet
  hours and prefs at send time (not just at render).
- Local notifications (Flutter local notifications) for in-session rest
  timer + same-day nudge when push unavailable — no server round-trip.

## Deep links

Every push carries `route` (allow-listed): `/workouts`, `/library/exercise/:slug`,
`/paywall?reason=renewal`. `app_router` validates host + path before navigate.

## Payload contract

```json
{ "title": "Time to train", "body": "Push day · 6 exercises",
  "route": "/workouts", "collapse_key": "reminder" }
```

No PII in title/body beyond first name (≤ 12 chars). Tokens rotated on
logout (deleted from `push_subscriptions`).

## Opt-in UX

- iOS: permission asked only after first completed workout (context beat).
- Android 13+: POST_NOTIFICATIONS runtime prompt at same moment.
- Declined → local-only mode; never re-prompt more than once per quarter.

## Testing

- Unit: preference merge + quiet-hour logic (Flutter test, P1).
- E2E: sandbox FCM/APNs device in QA checklist.
- pg_cron sender covered by db-tests for SQL part (P1).
