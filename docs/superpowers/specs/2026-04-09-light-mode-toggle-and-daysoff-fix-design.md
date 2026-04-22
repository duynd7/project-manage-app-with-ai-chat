# Design: Light/Dark Mode Toggle + Days-Off Data Leak Fix

**Date:** 2026-04-09  
**Scope:** Flutter app (`app/`)

---

## Problem Summary

Two issues to fix:

1. **No theme toggle** — `themeMode` is hardcoded to `ThemeMode.system` in `main.dart`. Users cannot switch between light/dark themes without changing OS settings.

2. **Days-off data leak between projects** — When loading a second XML project, stale `DaysOff` entries from the first project remain in the Hive `days_off` box. Because `resourceId` keys are scoped only by UID (e.g. `res_3`), two different projects with the same resource UID share data. The `currentDaysOff` getter filters by `_currentResources`, but since both projects have a `res_3`, the stale entry is picked up and rendered as `#312E81` (dark mode day-off color) on cells that should be plain working days.

---

## Design

### 1. ThemeController

**File:** `app/lib/providers/theme_controller.dart`

A `ChangeNotifier` that owns the app's `ThemeMode` and persists it via `SharedPreferences`.

```
ThemeController
  - _mode: ThemeMode (default: ThemeMode.system)
  + load(): Future<void>       — reads 'theme_mode' from SharedPreferences on startup
  + cycle(): Future<void>      — system → light → dark → system; saves & notifies
  + mode: ThemeMode            — getter for MaterialApp.themeMode
  + icon: IconData             — brightness_auto / brightness_5 / brightness_2
  + tooltip: String            — "System" / "Light" / "Dark"
```

**Persistence key:** `theme_mode` in `SharedPreferences`, stores the enum index (0/1/2).

**Dependency:** Add `shared_preferences` to `pubspec.yaml`.

### 2. MaterialApp wiring (`main.dart`)

- Add `ChangeNotifierProvider(create: (_) => ThemeController()..load())` to `MultiProvider`.
- Wrap `MaterialApp` in `Consumer<ThemeController>` and bind `themeMode: controller.mode`.
- Remove the hardcoded `ThemeMode.system`.

### 3. Toggle button placement

A `Consumer<ThemeController>` `IconButton` added to the AppBar `actions` list in:

- `app/lib/screens/home_screen.dart` — in `_buildAppBar`, before the existing upload `IconButton`.
- `app/lib/screens/project_viewer_screen.dart` — in the AppBar actions.

No new widget file needed; inline `Consumer` is sufficient.

### 4. Days-off data leak fix (`project_provider.dart`)

**Root cause:** `_saveProject` calls `_daysOffBox.put(d.resourceId, d)` without clearing stale entries first. Keys collide across projects with the same resource UID.

**Fix:** In `_saveProject`, before inserting new `DaysOff` entries, clear all existing entries in `_daysOffBox` unconditionally. This is safe because:
- The app only has one active project at a time.
- `_daysOffBox` is a transient cache derived from the current XML — it has no multi-project history value.

```dart
if (daysOff != null) {
  await _daysOffBox.clear();  // remove all stale entries
  for (final d in daysOff) {
    await _daysOffBox.put(d.resourceId, d);
  }
}
```

**No schema migration needed** — same key format, same `DaysOff` model.

**Invalidate cache:** Ensure `_daysOffCacheValid = false` is set after the clear+put sequence (already done at line 244 in the import path; verify for all callers).

---

## Files to change

| File | Change |
|---|---|
| `app/pubspec.yaml` | Add `shared_preferences` dependency |
| `app/lib/providers/theme_controller.dart` | **New file** — ThemeController |
| `app/lib/main.dart` | Add ThemeController provider; bind themeMode |
| `app/lib/screens/home_screen.dart` | Add theme toggle IconButton to AppBar |
| `app/lib/screens/project_viewer_screen.dart` | Add theme toggle IconButton to AppBar |
| `app/lib/providers/project_provider.dart` | Clear `_daysOffBox` before inserting new entries in `_saveProject` |

---

## Out of scope

- No changes to `AppColors` or the theme definitions themselves (already complete).
- No changes to `DaysOff` model or Hive schema.
- No animation on theme switch (Flutter handles this automatically via `AnimatedTheme`).
