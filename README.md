# LockIn Android

A minimalist, Liquid-Glass Android focus lockbox built with Flutter and native Kotlin.

## Features

- **Full Phone & Selected Apps Lock:** Uses immersive sticky fullscreen + native Android Screen Pinning (`startLockTask`) with fullscreen/window metrics verification, non-removable full-screen overlay protection, Direct Boot / reboot-safe recovery (`BOOT_COUNT`), and multi-OEM Settings/PackageInstaller anti-tamper guards.
- **Pomodoro Focus & Breaks:** Optional Pomodoro cycle mode (`Focus`, `Break`, `Rounds`) that alternates locked focus blocks with automatic unlocked break countdowns, live notifications, `Start Next Round` skip, and safe break-time `End Pomodoro` exit.
- **Notification Filtering & Read-Only Cards:** Snoozes distracting notifications during a lock, restores them automatically when unlocked, and renders chosen allowlisted apps as read-only glass cards (no Reply/Open actions).
- **Chameleon Cipher Lock:** Early unlock barrier featuring 3 colored numbered arcs, non-repeating mutating cognitive rules (Stroop traps, mental math, logic filters), variable spin physics, ghost fading, 4 tries max (10 fails/try), and escalating cooldowns (`5m -> 10m -> 20m -> lockout`).
- **Auto-Lock Schedules & Class Lock:** Exact Start-to-End minute scheduling up to 40 weekly slots via `AlarmManager`, with optional **Strict Class Lock** (Emergency Open only).
- **Weekly Emergency Seals & Math Challenge:** Weekly emergency seals (`5/wk` base) with an unlocked-only 6-problem Intermediate Math Challenge to earn bonus seals.
- **Phone Screen Time Graph:** 7-day / 30-day scrubbable daily screen time line chart and Top Used apps card powered locally via `UsageStatsManager`.

## Project Layout

- `lib/` — Flutter UI, game/math engines, charts, themes, and MethodChannel client (`com.lockin.app/lock`)
- `android/app/src/main/kotlin/com/lockin/app/` — Native Kotlin services (`MainActivity`, `LockStateStore`, `LockForegroundService`, `LockAccessibilityService`, `LockNotificationListenerService`, `ScheduleAlarmManager`, `ScheduleAlarmReceiver`, `ScreenTimeStatsProvider`, `BootReceiver`)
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
