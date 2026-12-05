# LockIn Android

A minimalist, Liquid-Glass Android focus lockbox built with Flutter and native Kotlin.

## Features

- **Hardened Full Phone & Selected Apps Lock:** Uses Accessibility Focus Shield (`TYPE_ACCESSIBILITY_OVERLAY`) over other apps, OEM floating windows, sidebars, and Settings tampering, paired with Device Admin Uninstall Protection (`LockDeviceAdminReceiver`), Unrestricted Battery exemption, reboot/`BOOT_COUNT` recovery, and optional Screen Pinning.
- **Timer & Custom Pomodoro Mode:** Dedicated `Timer` / `Pomodoro` tabs on Home with independent duration controls: scrollable `Focus Timer` (`1m` to `6h`), color-separated `Break Timer` (`1m` to `60m`), and `Rounds` stepper (`2` to `12`), automatically unlocking on breaks and re-locking for the next focus round.
- **Notification Filtering & Read-Only Cards:** Snoozes distracting notifications during a lock, restores them automatically when unlocked, and renders chosen allowlisted apps as read-only glass cards (no Reply/Open actions).
- **Chameleon Cipher Lock:** Early unlock barrier featuring 3 colored numbered arcs, non-repeating mutating cognitive rules (Stroop traps, mental math, logic filters), variable spin physics, ghost fading, 4 tries max (10 fails/try), and escalating cooldowns (`5m -> 10m -> 20m -> lockout`).
- **Auto-Lock Schedules & Class Lock:** Exact Start-to-End minute scheduling up to 40 weekly slots via `AlarmManager`, with optional **Strict Class Lock** (Emergency Open only).
- **Weekly Emergency Seals & Math Challenge:** Weekly emergency seals (`5/wk` base) with an unlocked-only 6-problem Intermediate Math Challenge to earn bonus seals.
- **Phone Screen Time Graph:** 7-day / 30-day scrubbable daily screen time line chart and Top Used apps card powered locally via `UsageStatsManager`.

## Project Layout

- `lib/` — Flutter UI, game/math engines, charts, themes, and MethodChannel client (`com.lockin.app/lock`)
- `android/app/src/main/kotlin/com/lockin/app/` — Native Kotlin services (`MainActivity`, `LockStateStore`, `LockForegroundService`, `LockAccessibilityService`, `LockDeviceAdminReceiver`, `LockNotificationListenerService`, `ScheduleAlarmManager`, `ScheduleAlarmReceiver`, `ScreenTimeStatsProvider`, `BootReceiver`)
- `test/widget_test.dart` — Unit & widget test suite

## Local Setup & Verification

```bash
flutter pub get
flutter analyze
flutter test
flutter build apk --release
```

Prebuilt release APKs are published under **GitHub Releases** (`LockIn.apk`) rather than committed to git history.

## Collaborator Guidelines

- On Flutter 3.50+, always import `package:material_ui/material_ui.dart` and `package:cupertino_ui/cupertino_ui.dart` rather than deprecated `package:flutter/material.dart` or `package:flutter/cupertino.dart`.
- Run `flutter analyze` and `flutter test` cleanly before pushing changes.
