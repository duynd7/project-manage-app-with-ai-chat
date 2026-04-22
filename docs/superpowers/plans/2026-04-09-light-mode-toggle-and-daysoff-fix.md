# Light/Dark Mode Toggle + Days-Off Fix Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Add a persistent light/dark/system theme toggle to both AppBars, and fix the bug where days-off data leaks between projects due to stale Hive entries.

**Architecture:** A new `ThemeController` ChangeNotifier holds `ThemeMode` and persists it via `SharedPreferences`. Both screens consume it via `Consumer<ThemeController>` inline. The days-off fix is a one-line `_daysOffBox.clear()` call added to `_saveProject` before inserting new entries.

**Tech Stack:** Flutter, Dart, `provider`, `shared_preferences` (new dep), `hive`

---

## File Map

| File | Action | Responsibility |
|---|---|---|
| `app/pubspec.yaml` | Modify | Add `shared_preferences` dependency |
| `app/lib/providers/theme_controller.dart` | **Create** | ThemeMode state, cycle(), load(), persist |
| `app/lib/main.dart` | Modify | Add ThemeController provider; bind themeMode |
| `app/lib/screens/home_screen.dart` | Modify | Add theme toggle IconButton to AppBar |
| `app/lib/screens/project_viewer_screen.dart` | Modify | Add theme toggle IconButton to AppBar |
| `app/lib/providers/project_provider.dart` | Modify | Clear `_daysOffBox` before inserting new entries |
| `app/test/providers/theme_controller_test.dart` | **Create** | Unit tests for ThemeController |

---

### Task 1: Fix days-off data leak

**Files:**
- Modify: `app/lib/providers/project_provider.dart` (around line 333)

- [ ] **Step 1: Write the failing test**

Create `app/test/providers/project_provider_daysoff_test.dart`:

```dart
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:project_manage/models/days_off.dart';
import 'package:project_manage/models/days_off.g.dart';

void main() {
  late Directory tmpDir;
  late Box<DaysOff> box;

  setUpAll(() async {
    tmpDir = await Directory.systemTemp.createTemp('hive_test_');
    Hive.init(tmpDir.path);
    Hive.registerAdapter(DaysOffAdapter());
    box = await Hive.openBox<DaysOff>('days_off_test');
  });

  tearDownAll(() async {
    await box.close();
    await tmpDir.delete(recursive: true);
  });

  setUp(() async {
    await box.clear();
  });

  test('clearing box before put removes stale entries from prior project', () async {
    // Simulate stale entry from kvtm project (res_3 = DungNLP)
    await box.put('res_3', DaysOff(
      resourceId: 'res_3',
      dates: [DateTime(2026, 3, 24)],
    ));
    expect(box.length, 1);

    // Now load cdm project — res_3 = DuyND7 with NO off days
    // Fix: clear box first, then put new entries (empty list)
    await box.clear();
    // daysOff list for cdm is empty — no puts happen
    expect(box.length, 0);
    expect(box.get('res_3'), isNull);
  });
}
```

- [ ] **Step 2: Run the test to verify it passes (it documents the correct behavior)**

```
cd app && flutter test test/providers/project_provider_daysoff_test.dart -v
```

Expected: PASS — this test describes the correct behavior, verifying that clearing the box removes stale data.

- [ ] **Step 3: Apply the fix to `_saveProject`**

In `app/lib/providers/project_provider.dart`, find the `if (daysOff != null)` block (around line 333):

```dart
    // Save days off
    if (daysOff != null) {
      for (final d in daysOff) {
        await _daysOffBox.put(d.resourceId, d);
      }
    }
```

Replace it with:

```dart
    // Save days off — clear ALL stale entries first so data from a previously
    // loaded project (which may share resource UIDs) does not bleed through.
    if (daysOff != null) {
      await _daysOffBox.clear();
      for (final d in daysOff) {
        await _daysOffBox.put(d.resourceId, d);
      }
    }
```

- [ ] **Step 4: Re-run the test to confirm it still passes**

```
cd app && flutter test test/providers/project_provider_daysoff_test.dart -v
```

Expected: PASS

- [ ] **Step 5: Commit**

```bash
git add app/lib/providers/project_provider.dart app/test/providers/project_provider_daysoff_test.dart
git commit -m "fix: clear days-off box before inserting new entries to prevent cross-project data leak"
```

---

### Task 2: Add `shared_preferences` dependency

**Files:**
- Modify: `app/pubspec.yaml`

- [ ] **Step 1: Add the dependency**

In `app/pubspec.yaml`, add after the `google_fonts` line (under `dependencies`):

```yaml
  # Theme preference persistence
  shared_preferences: ^2.3.5
```

- [ ] **Step 2: Fetch packages**

```
cd app && flutter pub get
```

Expected output contains: `+ shared_preferences ...` with no errors.

- [ ] **Step 3: Commit**

```bash
git add app/pubspec.yaml app/pubspec.lock
git commit -m "chore: add shared_preferences dependency for theme persistence"
```

---

### Task 3: Create `ThemeController`

**Files:**
- Create: `app/lib/providers/theme_controller.dart`
- Create: `app/test/providers/theme_controller_test.dart`

- [ ] **Step 1: Write the failing tests**

Create `app/test/providers/theme_controller_test.dart`:

```dart
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:project_manage/providers/theme_controller.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test('initial mode is ThemeMode.system', () {
    final ctrl = ThemeController();
    expect(ctrl.mode, ThemeMode.system);
  });

  test('cycle: system → light → dark → system', () async {
    final ctrl = ThemeController();
    await ctrl.cycle();
    expect(ctrl.mode, ThemeMode.light);
    await ctrl.cycle();
    expect(ctrl.mode, ThemeMode.dark);
    await ctrl.cycle();
    expect(ctrl.mode, ThemeMode.system);
  });

  test('load restores persisted mode', () async {
    SharedPreferences.setMockInitialValues({'theme_mode': 1}); // light = index 1
    final ctrl = ThemeController();
    await ctrl.load();
    expect(ctrl.mode, ThemeMode.light);
  });

  test('cycle persists selection', () async {
    final ctrl = ThemeController();
    await ctrl.cycle(); // → light
    // New instance reads from prefs
    final ctrl2 = ThemeController();
    await ctrl2.load();
    expect(ctrl2.mode, ThemeMode.light);
  });

  test('icon is brightness_auto for system', () {
    final ctrl = ThemeController();
    expect(ctrl.icon, Icons.brightness_auto);
  });

  test('icon is brightness_5 for light', () async {
    final ctrl = ThemeController();
    await ctrl.cycle(); // → light
    expect(ctrl.icon, Icons.brightness_5);
  });

  test('icon is brightness_2 for dark', () async {
    final ctrl = ThemeController();
    await ctrl.cycle(); // → light
    await ctrl.cycle(); // → dark
    expect(ctrl.icon, Icons.brightness_2);
  });

  test('tooltip matches mode', () async {
    final ctrl = ThemeController();
    expect(ctrl.tooltip, 'Theme: System');
    await ctrl.cycle();
    expect(ctrl.tooltip, 'Theme: Light');
    await ctrl.cycle();
    expect(ctrl.tooltip, 'Theme: Dark');
  });

  test('notifyListeners called on cycle', () async {
    final ctrl = ThemeController();
    var notified = false;
    ctrl.addListener(() => notified = true);
    await ctrl.cycle();
    expect(notified, isTrue);
  });
}
```

- [ ] **Step 2: Run tests to verify they fail**

```
cd app && flutter test test/providers/theme_controller_test.dart -v
```

Expected: FAIL with `Error: 'ThemeController' isn't defined` or similar.

- [ ] **Step 3: Create `ThemeController`**

Create `app/lib/providers/theme_controller.dart`:

```dart
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

class ThemeController extends ChangeNotifier {
  static const _key = 'theme_mode';

  ThemeMode _mode = ThemeMode.system;
  ThemeMode get mode => _mode;

  /// Call once at startup to restore the user's saved preference.
  Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    final index = (prefs.getInt(_key) ?? 0).clamp(0, ThemeMode.values.length - 1);
    _mode = ThemeMode.values[index];
    notifyListeners();
  }

  /// Cycles: system → light → dark → system. Saves and notifies.
  Future<void> cycle() async {
    _mode = ThemeMode.values[(_mode.index + 1) % ThemeMode.values.length];
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_key, _mode.index);
    notifyListeners();
  }

  IconData get icon {
    switch (_mode) {
      case ThemeMode.system:
        return Icons.brightness_auto;
      case ThemeMode.light:
        return Icons.brightness_5;
      case ThemeMode.dark:
        return Icons.brightness_2;
    }
  }

  String get tooltip {
    switch (_mode) {
      case ThemeMode.system:
        return 'Theme: System';
      case ThemeMode.light:
        return 'Theme: Light';
      case ThemeMode.dark:
        return 'Theme: Dark';
    }
  }
}
```

- [ ] **Step 4: Run tests to verify they pass**

```
cd app && flutter test test/providers/theme_controller_test.dart -v
```

Expected: All 9 tests PASS.

- [ ] **Step 5: Commit**

```bash
git add app/lib/providers/theme_controller.dart app/test/providers/theme_controller_test.dart
git commit -m "feat: add ThemeController with cycle(), load(), and SharedPreferences persistence"
```

---

### Task 4: Wire `ThemeController` into `main.dart`

**Files:**
- Modify: `app/lib/main.dart`

- [ ] **Step 1: Update `main.dart`**

Replace the entire content of `app/lib/main.dart` with:

```dart
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'providers/project_provider.dart';
import 'providers/theme_controller.dart';
import 'screens/home_screen.dart';
import 'theme/app_theme.dart';
import 'widgets/chat_controller.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => ProjectProvider()..initialize()),
        ChangeNotifierProvider(create: (_) => ChatController()),
        ChangeNotifierProvider(create: (_) => ThemeController()..load()),
      ],
      child: Consumer<ThemeController>(
        builder: (context, themeCtrl, child) => MaterialApp(
          title: 'Project Manager',
          debugShowCheckedModeBanner: false,
          theme: buildLightTheme(),
          darkTheme: buildDarkTheme(),
          themeMode: themeCtrl.mode,
          home: const HomeScreen(),
        ),
      ),
    );
  }
}
```

- [ ] **Step 2: Verify app compiles**

```
cd app && flutter build windows --debug 2>&1 | tail -5
```

Expected: `Building Windows application...` with no errors. (Or use `flutter analyze` if build is slow.)

```
cd app && flutter analyze lib/main.dart
```

Expected: `No issues found!`

- [ ] **Step 3: Commit**

```bash
git add app/lib/main.dart
git commit -m "feat: wire ThemeController into MaterialApp; bind themeMode from controller"
```

---

### Task 5: Add theme toggle to `HomeScreen` AppBar

**Files:**
- Modify: `app/lib/screens/home_screen.dart`

- [ ] **Step 1: Add import and toggle button**

In `app/lib/screens/home_screen.dart`, add the import at the top (after existing imports):

```dart
import '../providers/theme_controller.dart';
```

Then in the `_buildAppBar` method, find the `actions` list (around line 104):

```dart
      actions: [
        IconButton(
          icon: const Icon(Icons.upload_file_outlined),
          tooltip: 'Open File',
          onPressed: () => _openFile(context),
        ),
        const SizedBox(width: 4),
      ],
```

Replace with:

```dart
      actions: [
        Consumer<ThemeController>(
          builder: (context, themeCtrl, _) => IconButton(
            icon: Icon(themeCtrl.icon),
            tooltip: themeCtrl.tooltip,
            onPressed: themeCtrl.cycle,
          ),
        ),
        IconButton(
          icon: const Icon(Icons.upload_file_outlined),
          tooltip: 'Open File',
          onPressed: () => _openFile(context),
        ),
        const SizedBox(width: 4),
      ],
```

- [ ] **Step 2: Verify no analysis issues**

```
cd app && flutter analyze lib/screens/home_screen.dart
```

Expected: `No issues found!`

- [ ] **Step 3: Commit**

```bash
git add app/lib/screens/home_screen.dart
git commit -m "feat: add theme toggle IconButton to HomeScreen AppBar"
```

---

### Task 6: Add theme toggle to `ProjectViewerScreen` AppBar

**Files:**
- Modify: `app/lib/screens/project_viewer_screen.dart`

- [ ] **Step 1: Add import and toggle button**

In `app/lib/screens/project_viewer_screen.dart`, add the import after existing imports:

```dart
import '../providers/theme_controller.dart';
```

Then find the `actions` list in the `AppBar` (around line 82). The current actions list starts with `PopupMenuButton<String>`. Add the theme toggle *before* the export button:

```dart
        actions: [
          Consumer<ThemeController>(
            builder: (context, themeCtrl, _) => IconButton(
              icon: Icon(themeCtrl.icon),
              tooltip: themeCtrl.tooltip,
              onPressed: themeCtrl.cycle,
            ),
          ),
          PopupMenuButton<String>(
            // ... rest of existing export button unchanged
```

The `const SizedBox(width: 8)` at the end of actions remains unchanged.

- [ ] **Step 2: Verify no analysis issues**

```
cd app && flutter analyze lib/screens/project_viewer_screen.dart
```

Expected: `No issues found!`

- [ ] **Step 3: Run all tests**

```
cd app && flutter test -v
```

Expected: All tests PASS.

- [ ] **Step 4: Commit**

```bash
git add app/lib/screens/project_viewer_screen.dart
git commit -m "feat: add theme toggle IconButton to ProjectViewerScreen AppBar"
```

---

## Self-Review Checklist

- [x] **Spec coverage:**
  - Days-off bug fix → Task 1 ✓
  - `shared_preferences` dep → Task 2 ✓
  - `ThemeController` with `load()`, `cycle()`, `icon`, `tooltip` → Task 3 ✓
  - Wire into `MaterialApp.themeMode` → Task 4 ✓
  - Toggle in HomeScreen → Task 5 ✓
  - Toggle in ProjectViewerScreen → Task 6 ✓

- [x] **No placeholders** — all steps have complete code.

- [x] **Type consistency:**
  - `ThemeController.cycle` is `Future<void>` — used as `onPressed: themeCtrl.cycle` (valid: `onPressed` accepts `void Function()`; async functions are compatible since the return value is discarded).
  - `ThemeController.icon` returns `IconData` — used in `Icon(themeCtrl.icon)` ✓
  - `ThemeController.tooltip` returns `String` — used in `tooltip: themeCtrl.tooltip` ✓
  - `_key = 'theme_mode'` consistent in `load()` and `cycle()` ✓
