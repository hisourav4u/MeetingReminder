# MeetingReminder

A tiny macOS menu-bar app that flies an aeroplane banner (✈️) across the screen a
few minutes before your next Google Calendar meeting — because a notification parked
in the corner is a notification you ignore.

## What it does

- Reads your next Google Calendar event.
- Flies a hard-to-miss banner across the screen before it starts.
- Lives in the menu bar; no dock icon, no window to manage.

## Build & run

Swift Package Manager, macOS 14+.

```
./build_and_run.sh
```

This builds with SPM, assembles a `.app` bundle, ad-hoc signs it and launches it.
Look for the ✈️ in your menu bar, then connect your calendar from its menu.

## Stack

Swift · SwiftUI · Swift Package Manager · Google Calendar. Menu-bar app
(`LSUIElement`), macOS 14+.

## Licence

MIT — see [LICENSE](LICENSE).
