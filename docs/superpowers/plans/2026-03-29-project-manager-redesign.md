# Project Manager Redesign Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Rebuild the project viewer with Gantt/Team Planner views (CustomPainter), simplified Member/Backup resource types, day-level scheduling, members' days-off shading, a 4-week filter window, a Claude chat panel, and HTML export.

**Architecture:** A shared `ChartPainter` (CustomPainter) renders both Gantt and Team Planner views using scroll offsets passed from `ChartWidget`. The `ProjectProvider` gains a `filterAnchorDate` and a `daysOff` Hive box. The Claude chat panel calls the Anthropic Messages API directly using an API key stored in `flutter_secure_storage`.

**Tech Stack:** Flutter/Dart, Hive (local DB), CustomPainter, `http` package (Claude API), `flutter_secure_storage` (API key), `url_launcher` (open docs in browser), `file_picker` (save export), `build_runner` + `hive_generator` (adapter codegen).

---

## File Map

| Action | Path | Responsibility |
|---|---|---|
| Create | `app/lib/models/days_off.dart` | DaysOff Hive model (typeId 7) |
| Create | `app/lib/widgets/chart_painter.dart` | CustomPainter — grid, headers, bars, chips, day-off shading |
| Create | `app/lib/widgets/chart_widget.dart` | Scroll management wrapping ChartPainter |
| Create | `app/lib/widgets/filter_bar.dart` | 4-week window nav bar |
| Create | `app/lib/widgets/chat_panel.dart` | Claude chat UI widget |
| Create | `app/lib/services/claude_service.dart` | Anthropic API calls + secure key storage |
| Create | `app/lib/services/export_service.dart` | HTML export generation |
| Create | `app/test/models/days_off_test.dart` | Unit tests for DaysOff helpers |
| Create | `app/test/services/export_service_test.dart` | Unit tests for export HTML |
| Create | `app/test/services/claude_service_test.dart` | Unit tests for context building |
| Modify | `app/lib/models/resource.dart` | ResourceType: work/material/cost → member/backup |
| Modify | `app/lib/models/task.dart` | `duration` (minutes) → `durationDays` (days) |
| Modify | `app/lib/providers/project_provider.dart` | Add filterAnchorDate, daysOff box, DaysOffAdapter |
| Modify | `app/lib/screens/project_viewer_screen.dart` | New 4-tab layout + FilterBar + ChatPanel |
| Modify | `app/lib/services/ms_project_parser.dart` | Parse calendar exceptions; duration in days |
| Modify | `app/pubspec.yaml` | Add http, flutter_secure_storage, url_launcher |

---

## Task 1: Add New Dependencies

**Files:**
- Modify: `app/pubspec.yaml`

- [ ] **Step 1: Add dependencies**

Open `app/pubspec.yaml`. Under `dependencies:`, add after `uuid`:

```yaml
  # HTTP client for Claude API
  http: ^1.2.2

  # Secure storage for Claude API key
  flutter_secure_storage: ^9.2.2

  # Open URLs in browser
  url_launcher: ^6.3.1
```

- [ ] **Step 2: Fetch packages**

```bash
cd app && flutter pub get
```

Expected: `Resolving dependencies... Got dependencies!`

- [ ] **Step 3: Commit**

```bash
git -C .. add app/pubspec.yaml app/pubspec.lock
git -C .. commit -m "feat: add http, flutter_secure_storage, url_launcher deps"
```

---

## Task 2: DaysOff Model

**Files:**
- Create: `app/lib/models/days_off.dart`
- Create: `app/test/models/days_off_test.dart`

- [ ] **Step 1: Write the failing test**

Create `app/test/models/days_off_test.dart`:

```dart
import 'package:flutter_test/flutter_test.dart';
import 'package:project_manage/models/days_off.dart';

void main() {
  group('DaysOff', () {
    test('containsDate returns true for a matching date', () {
      final daysOff = DaysOff(
        resourceId: 'res_1',
        dates: [DateTime(2026, 3, 25), DateTime(2026, 3, 26)],
      );
      expect(daysOff.containsDate(DateTime(2026, 3, 25, 9, 0)), isTrue);
    });

    test('containsDate ignores time component', () {
      final daysOff = DaysOff(
        resourceId: 'res_1',
        dates: [DateTime(2026, 4, 1)],
      );
      expect(daysOff.containsDate(DateTime(2026, 4, 1, 23, 59)), isTrue);
      expect(daysOff.containsDate(DateTime(2026, 4, 2)), isFalse);
    });

    test('datesInRange returns only dates within window', () {
      final daysOff = DaysOff(
        resourceId: 'res_1',
        dates: [
          DateTime(2026, 3, 20),
          DateTime(2026, 3, 25),
          DateTime(2026, 4, 5),
        ],
      );
      final result = daysOff.datesInRange(
        DateTime(2026, 3, 23),
        DateTime(2026, 3, 30),
      );
      expect(result, [DateTime(2026, 3, 25)]);
    });
  });
}
```

- [ ] **Step 2: Run test to verify it fails**

```bash
cd app && flutter test test/models/days_off_test.dart
```

Expected: FAIL — `Target of URI doesn't exist: 'package:project_manage/models/days_off.dart'`

- [ ] **Step 3: Create the model and generate the adapter**

Create `app/lib/models/days_off.dart`:

```dart
import 'package:hive/hive.dart';

part 'days_off.g.dart';

@HiveType(typeId: 7)
class DaysOff extends HiveObject {
  @HiveField(0)
  String resourceId;

  @HiveField(1)
  List<DateTime> dates;

  DaysOff({required this.resourceId, required this.dates});

  /// Returns true if [date] (ignoring time) is in the days-off list.
  bool containsDate(DateTime date) {
    final d = DateTime(date.year, date.month, date.day);
    return dates.any((o) => DateTime(o.year, o.month, o.day) == d);
  }

  /// Returns dates that fall within [start]..[end] inclusive (date only).
  List<DateTime> datesInRange(DateTime start, DateTime end) {
    final s = DateTime(start.year, start.month, start.day);
    final e = DateTime(end.year, end.month, end.day);
    return dates.where((d) {
      final day = DateTime(d.year, d.month, d.day);
      return !day.isBefore(s) && !day.isAfter(e);
    }).toList();
  }
}
```

- [ ] **Step 3b: Generate the Hive adapter**

`days_off.dart` has `part 'days_off.g.dart'` — the file must exist before the tests compile.

```bash
cd app && dart run build_runner build --delete-conflicting-outputs
```

Expected: `Succeeded after ...` and `days_off.g.dart` is created.

- [ ] **Step 4: Run test to verify it passes**

```bash
cd app && flutter test test/models/days_off_test.dart
```

Expected: PASS (3 tests)

- [ ] **Step 5: Commit**

```bash
git -C .. add app/lib/models/days_off.dart app/test/models/days_off_test.dart
git -C .. commit -m "feat: add DaysOff model with containsDate and datesInRange"
```

---

## Task 3: Simplify ResourceType to Member/Backup

**Files:**
- Modify: `app/lib/models/resource.dart`

> **Note:** This changes the enum values stored in Hive. Existing Hive data must be cleared and re-imported from XML after this change. Old index 0 (work) maps to `member`, old index 1 (material) and 2 (cost) are now out of range.

- [ ] **Step 1: Replace ResourceType enum and update usages**

In `app/lib/models/resource.dart`, replace the `ResourceType` enum at the bottom of the file:

```dart
@HiveType(typeId: 5)
enum ResourceType {
  @HiveField(0)
  member,
  @HiveField(1)
  backup,
}
```

In the same file, update the default value in the constructor and `create()` factory:

```dart
// In constructor default:
this.type = ResourceType.member,

// In Resource.create():
factory Resource.create({required String projectId}) {
  return Resource(
    id: _generateId(),
    projectId: projectId,
    name: 'New Resource',
    type: ResourceType.member,
    maxUnits: 100,
  );
}
```

Add a convenience getter after the existing getters:

```dart
bool get isMember => type == ResourceType.member;
bool get isBackup => type == ResourceType.backup;
```

- [ ] **Step 2: Update project_viewer_screen.dart _resourceTypeToString**

In `app/lib/screens/project_viewer_screen.dart`, replace `_resourceTypeToString`:

```dart
String _resourceTypeToString(ResourceType type) {
  switch (type) {
    case ResourceType.member:
      return 'Member';
    case ResourceType.backup:
      return 'Backup';
  }
}
```

- [ ] **Step 3: Verify no compile errors**

```bash
cd app && flutter analyze
```

Expected: No errors (possibly warnings about unused imports, ignore those).

- [ ] **Step 4: Commit**

```bash
git -C .. add app/lib/models/resource.dart app/lib/screens/project_viewer_screen.dart
git -C .. commit -m "feat: simplify ResourceType to member/backup"
```

---

## Task 4: Rename Task.duration to durationDays

**Files:**
- Modify: `app/lib/models/task.dart`
- Modify: `app/lib/screens/project_viewer_screen.dart`
- Modify: `app/lib/screens/home_screen.dart` (if referenced)

> **Note:** `@HiveField(9)` index is kept identical so Hive can still read the field. The stored integer now represents days (not minutes). Existing stored data will give wrong values — clear Hive boxes and re-import XML.

- [ ] **Step 1: Rename field and update Task model**

In `app/lib/models/task.dart`:

Change the field declaration (keep `@HiveField(9)`):
```dart
@HiveField(9)
int durationDays; // Duration in calendar days
```

Update the constructor parameter:
```dart
required this.durationDays,
```

Update `Task.create()`:
```dart
factory Task.create({required String projectId}) {
  return Task(
    id: _generateId(),
    projectId: projectId,
    name: 'New Task',
    durationDays: 1,
    constraintType: TaskConstraint.asSoonAsPossible,
    type: TaskType.fixedUnits,
  );
}
```

Replace the `durationInHours` getter with:
```dart
double get durationInDays => durationDays.toDouble();
```

Update `copyWith` parameter name:
```dart
// in copyWith signature:
int? durationDays,
// in return statement:
durationDays: durationDays ?? this.durationDays,
```

Update `toJson` and `fromJson`:
```dart
// toJson:
'durationDays': durationDays,

// fromJson:
durationDays: json['durationDays'] as int? ?? json['duration'] as int? ?? 1,
```

The `fromJson` fallback `?? json['duration']` handles any JSON from the old format. The fallback `?? 1` ensures 0 is never stored.

- [ ] **Step 2: Fix project_viewer_screen.dart**

In `app/lib/screens/project_viewer_screen.dart`, find the `_TaskTile` widget trailing column:

```dart
Text(
  '${task.durationInDays.toStringAsFixed(1)}d',
  style: Theme.of(context).textTheme.bodySmall,
),
```

Also update the Overview tab `totalDuration` calculation:
```dart
final totalDuration = tasks.fold<int>(0, (sum, t) => sum + t.durationDays);
// ...
value: '${totalDuration}d',  // was: '${(totalDuration / 60).toStringAsFixed(1)}h'
```

And `totalWork` — remove it from the Overview (work in minutes is no longer meaningful at day level). Replace the Total Work stat card with a Resources count:
```dart
Expanded(
  child: _StatCard(
    icon: Icons.people,
    title: 'Members',
    value: provider.currentResources
        .where((r) => r.isMember)
        .length
        .toString(),
    color: Colors.purple,
  ),
),
```

- [ ] **Step 3: Verify no compile errors**

```bash
cd app && flutter analyze
```

Expected: No errors.

- [ ] **Step 4: Commit**

```bash
git -C .. add app/lib/models/task.dart app/lib/screens/project_viewer_screen.dart
git -C .. commit -m "feat: rename Task.duration to durationDays (calendar days unit)"
```

---

## Task 5: Rebuild Hive Adapters

**Files:**
- Regenerate: `app/lib/models/days_off.g.dart`
- Regenerate: `app/lib/models/resource.g.dart`
- Regenerate: `app/lib/models/task.g.dart`

- [ ] **Step 1: Run build_runner**

```bash
cd app && dart run build_runner build --delete-conflicting-outputs
```

Expected output includes:
```
[INFO] Generating build script...
[INFO] Building new asset graph...
[INFO] Running build...
[INFO] Succeeded after ...
```

The files `days_off.g.dart`, `resource.g.dart`, and `task.g.dart` will be created/updated.

- [ ] **Step 2: Register DaysOffAdapter in ProjectProvider**

In `app/lib/providers/project_provider.dart`, add inside `initialize()` after the existing adapter registrations:

```dart
if (!Hive.isAdapterRegistered(7)) {
  Hive.registerAdapter(DaysOffAdapter());    // typeId: 7
}
```

Add the import at the top of the file:
```dart
import '../models/days_off.dart';
```

Add the box declaration at the top of the class:
```dart
static const String _daysOffBoxName = 'days_off';
late Box<DaysOff> _daysOffBox;
```

Open the box in `initialize()` after the other `openBox` calls:
```dart
_daysOffBox = await Hive.openBox<DaysOff>(_daysOffBoxName);
```

Close it in `dispose()`:
```dart
_daysOffBox.close();
```

- [ ] **Step 3: Verify app compiles**

```bash
cd app && flutter build windows --debug 2>&1 | tail -5
```

Expected: `Building Windows application... ✓  Built build\windows\...`

- [ ] **Step 4: Commit**

```bash
git -C .. add app/lib/models/days_off.g.dart app/lib/models/resource.g.dart app/lib/models/task.g.dart app/lib/providers/project_provider.dart
git -C .. commit -m "feat: regenerate Hive adapters, register DaysOffAdapter"
```

---

## Task 6: Update ProjectProvider — Filter Window + DaysOff

**Files:**
- Modify: `app/lib/providers/project_provider.dart`

- [ ] **Step 1: Add filter state and helpers**

In `app/lib/providers/project_provider.dart`, add new fields and getters after `_errorMessage`:

```dart
DateTime _filterAnchorDate = _currentWeekMonday();

// Returns the Monday of the week containing [date].
static DateTime _currentWeekMonday() {
  final now = DateTime.now();
  final d = DateTime(now.year, now.month, now.day);
  // weekday: Mon=1 ... Sun=7
  return d.subtract(Duration(days: d.weekday - 1));
}

DateTime get filterAnchorDate => _filterAnchorDate;
DateTime get filterWindowStart =>
    _filterAnchorDate.subtract(const Duration(days: 14));
DateTime get filterWindowEnd =>
    _filterAnchorDate.add(const Duration(days: 14));

List<Task> get filteredTasks => _currentTasks.where((t) {
      if (t.startDate == null && t.finishDate == null) return false;
      final start = t.startDate ?? t.finishDate!;
      final end = t.finishDate ?? t.startDate!;
      return !end.isBefore(filterWindowStart) &&
          !start.isAfter(filterWindowEnd);
    }).toList();

Map<String, DaysOff> get currentDaysOff {
  return {
    for (final d in _daysOffBox.values
        .where((d) => _currentResources.any((r) => r.id == d.resourceId)))
      d.resourceId: d
  };
}

void shiftFilter(int weeks) {
  _filterAnchorDate =
      _filterAnchorDate.add(Duration(days: weeks * 7));
  notifyListeners();
}

void resetFilterToCurrentWeek() {
  _filterAnchorDate = _currentWeekMonday();
  notifyListeners();
}
```

- [ ] **Step 2: Save DaysOff in _saveProject**

In `_saveProject`, add after saving resources:

```dart
// Save days off
if (daysOff != null) {
  for (final d in daysOff) {
    await _daysOffBox.put(d.resourceId, d);
  }
}
```

Update the `_saveProject` signature:
```dart
Future<void> _saveProject(
  Project project, {
  List<Task>? tasks,
  List<Resource>? resources,
  List<DaysOff>? daysOff,
}) async {
```

- [ ] **Step 3: Thread daysOff through loadMsProjectFile**

In `loadMsProjectFile`, update the XML branch to extract and save DaysOff:

```dart
final daysOff = result['daysOff'] as List<DaysOff>?;
print('PROVIDER DEBUG: DaysOff from result: ${daysOff?.length ?? 0} items');

await _saveProject(project,
    tasks: tasks, resources: resources, daysOff: daysOff);

_currentProject = project;
_currentTasks = tasks ?? [];
_currentResources = resources ?? [];
_currentAssignments = [];
```

- [ ] **Step 4: Verify compile**

```bash
cd app && flutter analyze
```

Expected: No errors.

- [ ] **Step 5: Commit**

```bash
git -C .. add app/lib/providers/project_provider.dart
git -C .. commit -m "feat: add filter window state and DaysOff persistence to ProjectProvider"
```

---

## Task 7: Update MsProjectParser — Calendar Exceptions + Day Duration

**Files:**
- Modify: `app/lib/services/ms_project_parser.dart`

- [ ] **Step 1: Write failing test for calendar parsing**

Create `app/test/services/ms_project_parser_calendar_test.dart`:

```dart
import 'package:flutter_test/flutter_test.dart';
import 'package:project_manage/services/ms_project_parser.dart';
import 'package:project_manage/models/days_off.dart';

void main() {
  group('MsProjectParser calendar exceptions', () {
    test('parses single exception date', () async {
      const xml = '''<?xml version="1.0"?>
<Project xmlns="http://schemas.microsoft.com/project">
  <Calendars>
    <Calendar>
      <UID>1</UID>
      <Name>Standard</Name>
      <IsBaseCalendar>1</IsBaseCalendar>
      <Exceptions>
        <Exception>
          <TimePeriod>
            <FromDate>2026-03-25T00:00:00</FromDate>
            <ToDate>2026-03-25T00:00:00</ToDate>
          </TimePeriod>
          <DayWorking>0</DayWorking>
        </Exception>
      </Exceptions>
    </Calendar>
  </Calendars>
  <Resources>
    <Resource>
      <UID>1</UID>
      <Name>Alice</Name>
      <Type>0</Type>
      <CalendarUID>1</CalendarUID>
    </Resource>
  </Resources>
  <Tasks/>
  <Assignments/>
</Project>''';

      final result = await MsProjectParser.parseXmlString(xml);
      final daysOff = result['daysOff'] as List<DaysOff>?;
      expect(daysOff, isNotNull);
      expect(daysOff!.length, 1);
      expect(daysOff.first.dates, contains(DateTime(2026, 3, 25)));
    });

    test('duration parsed as days', () async {
      const xml = '''<?xml version="1.0"?>
<Project xmlns="http://schemas.microsoft.com/project">
  <Calendars/>
  <Resources/>
  <Tasks>
    <Task>
      <UID>1</UID>
      <Name>Task A</Name>
      <Duration>PT40H0M0S</Duration>
    </Task>
  </Tasks>
  <Assignments/>
</Project>''';

      final result = await MsProjectParser.parseXmlString(xml);
      final tasks = result['tasks'] as List;
      expect(tasks.first.durationDays, 5);
    });
  });
}
```

- [ ] **Step 2: Run to verify it fails**

```bash
cd app && flutter test test/services/ms_project_parser_calendar_test.dart
```

Expected: FAIL — `daysOff` key not in result, `durationDays` field doesn't exist yet.

- [ ] **Step 3: Add calendar parsing to MsProjectParser**

Open `app/lib/services/ms_project_parser.dart`. Add import at top:
```dart
import '../models/days_off.dart';
```

Add a private helper to parse calendars into a map of `calendarUid → List<DateTime>`:

```dart
/// Parses <Calendars> and returns a map of calendarUID → non-working dates.
static Map<int, List<DateTime>> _parseCalendarExceptions(XmlElement root) {
  final result = <int, List<DateTime>>{};
  final calendarsEl = _findElement(root, 'Calendars');
  if (calendarsEl == null) return result;

  for (final cal in _findAllChildElements(calendarsEl, 'Calendar')) {
    final uid = _getInt(cal, 'UID');
    if (uid == null) continue;

    final exceptionsEl = _findElement(cal, 'Exceptions');
    if (exceptionsEl == null) continue;

    final dates = <DateTime>[];
    for (final exc in _findAllChildElements(exceptionsEl, 'Exception')) {
      final working = _getInt(exc, 'DayWorking') ?? 1;
      if (working != 0) continue; // only collect non-working days

      final period = _findElement(exc, 'TimePeriod');
      if (period == null) continue;
      final from = _getDateTime(period, 'FromDate');
      final to = _getDateTime(period, 'ToDate');
      if (from == null) continue;

      // Expand date range day by day
      var current = DateTime(from.year, from.month, from.day);
      final endDate = to != null
          ? DateTime(to.year, to.month, to.day)
          : current;
      while (!current.isAfter(endDate)) {
        dates.add(current);
        current = current.add(const Duration(days: 1));
      }
    }
    result[uid] = dates;
  }
  return result;
}
```

Add a `_getDateTime` helper if not already present:
```dart
static DateTime? _getDateTime(XmlElement element, String tagName) {
  final text = _getString(element, tagName);
  if (text == null) return null;
  try {
    return DateTime.parse(text);
  } catch (_) {
    return null;
  }
}
```

Add a helper to parse `<CalendarUID>` from a resource element:
```dart
static int? _getCalendarUid(XmlElement element) =>
    _getInt(element, 'CalendarUID');
```

- [ ] **Step 4: Build DaysOff objects and return in result**

In `parseXmlString` (or `_parseProjectXml`), after parsing resources, add:

```dart
// Parse calendar exceptions
final calendarMap = _parseCalendarExceptions(root);

// Map resources to their DaysOff
final daysOffList = <DaysOff>[];
for (final resource in resources) {
  // Find the original resource XML element to get CalendarUID
  final resElements = _findAllChildElements(
      _findElement(root, 'Resources')!, 'Resource');
  for (final resEl in resElements) {
    final uid = _getInt(resEl, 'UID');
    if (uid == null) continue;
    if (resource.id != 'res_$uid') continue;
    final calUid = _getCalendarUid(resEl);
    if (calUid != null && calendarMap.containsKey(calUid)) {
      daysOffList.add(DaysOff(
        resourceId: resource.id,
        dates: calendarMap[calUid]!,
      ));
    }
  }
}

// Add to result map
result['daysOff'] = daysOffList;
```

- [ ] **Step 5: Change duration parsing to days**

Find the `_parseDuration` method (or inline duration parsing). Change it to return days:

```dart
/// Parses ISO 8601 duration string to whole calendar days.
/// PT8H0M0S → 1, PT40H0M0S → 5, P3D → 3.
static int _parseDurationToDays(String? duration) {
  if (duration == null || duration.isEmpty) return 1;
  // Try day format: P3D or P3DT0H
  final dayMatch = RegExp(r'P(\d+)D').firstMatch(duration);
  if (dayMatch != null) return int.parse(dayMatch.group(1)!);
  // Try hour format: PT8H or PT40H0M0S — divide by 8h/day
  final hourMatch = RegExp(r'PT(\d+)H').firstMatch(duration);
  if (hourMatch != null) {
    final hours = int.parse(hourMatch.group(1)!);
    return (hours / 8).round().clamp(1, 9999);
  }
  return 1;
}
```

In `_parseTask`, change the duration line from:
```dart
duration: _parseDuration(_getString(taskElement, 'Duration')) ?? 480,
```
to:
```dart
durationDays: _parseDurationToDays(_getString(taskElement, 'Duration')),
```

- [ ] **Step 6: Run tests**

```bash
cd app && flutter test test/services/ms_project_parser_calendar_test.dart
```

Expected: PASS (2 tests).

- [ ] **Step 7: Commit**

```bash
git -C .. add app/lib/services/ms_project_parser.dart app/test/services/ms_project_parser_calendar_test.dart
git -C .. commit -m "feat: parse calendar exceptions to DaysOff; duration now in days"
```

---

## Task 8: ChartPainter — Grid + Day Headers

**Files:**
- Create: `app/lib/widgets/chart_painter.dart`
- Create: `app/test/widgets/chart_painter_test.dart`

- [ ] **Step 1: Write failing test**

Create `app/test/widgets/chart_painter_test.dart`:

```dart
import 'package:flutter_test/flutter_test.dart';
import 'package:project_manage/widgets/chart_painter.dart';

void main() {
  group('ChartPainter layout helpers', () {
    test('dayIndexForDate returns 0 for windowStart', () {
      final start = DateTime(2026, 3, 16);
      final end = DateTime(2026, 4, 13);
      expect(ChartPainter.dayIndexForDate(DateTime(2026, 3, 16), start, end), 0);
    });

    test('dayIndexForDate returns correct index mid-window', () {
      final start = DateTime(2026, 3, 16);
      final end = DateTime(2026, 4, 13);
      expect(ChartPainter.dayIndexForDate(DateTime(2026, 3, 23), start, end), 7);
    });

    test('dayIndexForDate returns null for date outside window', () {
      final start = DateTime(2026, 3, 16);
      final end = DateTime(2026, 4, 13);
      expect(ChartPainter.dayIndexForDate(DateTime(2026, 3, 15), start, end), isNull);
    });

    test('isWeekend returns true for Saturday and Sunday', () {
      expect(ChartPainter.isWeekend(DateTime(2026, 3, 21)), isTrue); // Saturday
      expect(ChartPainter.isWeekend(DateTime(2026, 3, 22)), isTrue); // Sunday
      expect(ChartPainter.isWeekend(DateTime(2026, 3, 23)), isFalse); // Monday
    });
  });
}
```

- [ ] **Step 2: Run to verify fails**

```bash
cd app && flutter test test/widgets/chart_painter_test.dart
```

Expected: FAIL — file not found.

- [ ] **Step 3: Create ChartPainter with static helpers and grid painting**

Create `app/lib/widgets/chart_painter.dart`:

```dart
import 'package:flutter/material.dart';
import 'package:project_manage/models/task.dart';
import 'package:project_manage/models/resource.dart';
import 'package:project_manage/models/days_off.dart';

enum ChartMode { gantt, teamPlanner }

class ChartPainter extends CustomPainter {
  final ChartMode mode;
  final List<Task> tasks;
  final List<Resource> members; // ResourceType.member only
  final Map<String, DaysOff> daysOff; // resourceId → DaysOff
  final DateTime windowStart;
  final DateTime windowEnd;
  final double scrollX;
  final double scrollY;
  final double dayWidth;
  final double rowHeight;
  final double headerHeight;
  final double labelWidth;
  final DateTime today;

  // Colors
  static const Color _weekendColor = Color(0xFFE8EDF5);
  static const Color _dayOffColor = Color(0xFFB8C8E8);
  static const Color _todayColor = Color(0xFFFFF3E0);
  static const Color _gridLineColor = Color(0xFFE0E0E0);
  static const Color _headerBg = Color(0xFFF5F5F5);
  static const Color _taskBarColor = Color(0xFF4F8EF7);
  static const Color _milestoneColor = Color(0xFFFFAB00);

  const ChartPainter({
    required this.mode,
    required this.tasks,
    required this.members,
    required this.daysOff,
    required this.windowStart,
    required this.windowEnd,
    required this.scrollX,
    required this.scrollY,
    required this.today,
    this.dayWidth = 32.0,
    this.rowHeight = 36.0,
    this.headerHeight = 48.0,
    this.labelWidth = 120.0,
  });

  int get totalDays =>
      windowEnd.difference(windowStart).inDays + 1;

  int get totalRows =>
      mode == ChartMode.gantt ? tasks.length : members.length;

  double get totalContentWidth => totalDays * dayWidth;
  double get totalContentHeight => totalRows * rowHeight;

  /// Returns the 0-based column index for [date], or null if outside window.
  static int? dayIndexForDate(
      DateTime date, DateTime windowStart, DateTime windowEnd) {
    final d = DateTime(date.year, date.month, date.day);
    final s = DateTime(windowStart.year, windowStart.month, windowStart.day);
    final e = DateTime(windowEnd.year, windowEnd.month, windowEnd.day);
    if (d.isBefore(s) || d.isAfter(e)) return null;
    return d.difference(s).inDays;
  }

  static bool isWeekend(DateTime date) =>
      date.weekday == DateTime.saturday || date.weekday == DateTime.sunday;

  @override
  void paint(Canvas canvas, Size size) {
    _paintGrid(canvas, size);
    _paintHeader(canvas, size);
    _paintLabels(canvas, size);
    if (mode == ChartMode.gantt) {
      _paintGanttBars(canvas, size);
    } else {
      _paintTeamPlannerChips(canvas, size);
    }
  }

  void _paintGrid(Canvas canvas, Size size) {
    final contentRect = Rect.fromLTWH(
        labelWidth, headerHeight,
        size.width - labelWidth, size.height - headerHeight);
    canvas.save();
    canvas.clipRect(contentRect);

    final bgPaint = Paint();

    for (int col = 0; col < totalDays; col++) {
      final date = windowStart.add(Duration(days: col));
      final x = labelWidth + col * dayWidth - scrollX;
      if (x + dayWidth < labelWidth || x > size.width) continue;

      // Background color
      if (isWeekend(date)) {
        bgPaint.color = _weekendColor;
      } else if (_isToday(date)) {
        bgPaint.color = _todayColor;
      } else {
        bgPaint.color = Colors.white;
      }

      canvas.drawRect(
        Rect.fromLTWH(x, headerHeight, dayWidth,
            totalContentHeight - scrollY),
        bgPaint,
      );
    }

    // Horizontal row lines
    final linePaint = Paint()
      ..color = _gridLineColor
      ..strokeWidth = 1;
    for (int row = 0; row <= totalRows; row++) {
      final y = headerHeight + row * rowHeight - scrollY;
      if (y < headerHeight || y > size.height) continue;
      canvas.drawLine(
          Offset(labelWidth, y), Offset(size.width, y), linePaint);
    }

    // Vertical day lines
    for (int col = 0; col <= totalDays; col++) {
      final x = labelWidth + col * dayWidth - scrollX;
      if (x < labelWidth || x > size.width) continue;
      canvas.drawLine(
          Offset(x, headerHeight), Offset(x, size.height), linePaint);
    }

    canvas.restore();
  }

  bool _isToday(DateTime date) {
    return date.year == today.year &&
        date.month == today.month &&
        date.day == today.day;
  }

  void _paintDayOffCells(Canvas canvas, Size size,
      String? resourceId, int rowIndex) {
    if (resourceId == null) return;
    final off = daysOff[resourceId];
    if (off == null) return;

    final paint = Paint()..color = _dayOffColor;
    for (final date in off.datesInRange(windowStart, windowEnd)) {
      final col = dayIndexForDate(date, windowStart, windowEnd);
      if (col == null) continue;
      final x = labelWidth + col * dayWidth - scrollX;
      final y = headerHeight + rowIndex * rowHeight - scrollY;
      if (x + dayWidth < labelWidth || x > size.width) continue;
      canvas.drawRect(
          Rect.fromLTWH(x, y, dayWidth, rowHeight), paint);
    }
  }

  void _paintHeader(Canvas canvas, Size size) {
    // Sticky header — not clipped, drawn on top
    final headerBg = Paint()..color = _headerBg;
    canvas.drawRect(
        Rect.fromLTWH(0, 0, size.width, headerHeight), headerBg);

    final weekDays = ['M', 'T', 'W', 'T', 'F', 'S', 'S'];
    final dayStyle = const TextStyle(
        fontSize: 10, color: Colors.black87, fontWeight: FontWeight.w500);
    final dateStyle = const TextStyle(fontSize: 10, color: Colors.black54);

    for (int col = 0; col < totalDays; col++) {
      final date = windowStart.add(Duration(days: col));
      final x = labelWidth + col * dayWidth - scrollX;
      if (x + dayWidth < labelWidth || x > size.width) continue;

      _drawText(canvas, weekDays[date.weekday - 1], dayStyle,
          Offset(x + dayWidth / 2, headerHeight / 2 - 8),
          textAlign: TextAlign.center);
      _drawText(canvas, '${date.day}', dateStyle,
          Offset(x + dayWidth / 2, headerHeight / 2 + 6),
          textAlign: TextAlign.center);
    }

    // Corner
    canvas.drawRect(
        Rect.fromLTWH(0, 0, labelWidth, headerHeight), headerBg);
    final borderPaint = Paint()
      ..color = _gridLineColor
      ..strokeWidth = 1;
    canvas.drawLine(
        Offset(0, headerHeight), Offset(size.width, headerHeight), borderPaint);
    canvas.drawLine(
        Offset(labelWidth, 0), Offset(labelWidth, size.height), borderPaint);
  }

  void _paintLabels(Canvas canvas, Size size) {
    final labelBg = Paint()..color = const Color(0xFFFAFAFA);
    canvas.drawRect(
        Rect.fromLTWH(0, headerHeight, labelWidth,
            size.height - headerHeight),
        labelBg);

    final labelStyle = const TextStyle(fontSize: 11, color: Colors.black87);
    final rows = mode == ChartMode.gantt
        ? tasks.map((t) => t.name).toList()
        : members.map((r) => r.name).toList();

    for (int i = 0; i < rows.length; i++) {
      final y = headerHeight + i * rowHeight - scrollY;
      if (y + rowHeight < headerHeight || y > size.height) continue;
      _drawText(canvas, rows[i], labelStyle,
          Offset(8, y + rowHeight / 2),
          maxWidth: labelWidth - 12);
    }
  }

  void _paintGanttBars(Canvas canvas, Size size) {
    final barPaint = Paint()..color = _taskBarColor;
    final milestonePaint = Paint()..color = _milestoneColor;

    canvas.save();
    canvas.clipRect(Rect.fromLTWH(
        labelWidth, headerHeight,
        size.width - labelWidth, size.height - headerHeight));

    for (int i = 0; i < tasks.length; i++) {
      final task = tasks[i];
      final y = headerHeight + i * rowHeight - scrollY;
      if (y + rowHeight < headerHeight || y > size.height) continue;

      // Paint day-off cells for this task's resource
      _paintDayOffCells(canvas, size, task.resourceId, i);

      if (task.startDate == null || task.finishDate == null) continue;

      final startCol =
          dayIndexForDate(task.startDate!, windowStart, windowEnd);
      final endCol =
          dayIndexForDate(task.finishDate!, windowStart, windowEnd);

      // Clamp to visible window
      final visStart = startCol ?? 0;
      final visEnd = endCol ?? (totalDays - 1);

      final x = labelWidth + visStart * dayWidth - scrollX;
      final w = (visEnd - visStart + 1) * dayWidth;

      if (task.isMilestone) {
        // Draw diamond
        final cx = labelWidth + visStart * dayWidth + dayWidth / 2 - scrollX;
        final cy = y + rowHeight / 2;
        final path = Path()
          ..moveTo(cx, cy - 7)
          ..lineTo(cx + 7, cy)
          ..lineTo(cx, cy + 7)
          ..lineTo(cx - 7, cy)
          ..close();
        canvas.drawPath(path, milestonePaint);
      } else {
        final barY = y + rowHeight * 0.2;
        final barH = rowHeight * 0.6;
        final rrect = RRect.fromRectAndRadius(
            Rect.fromLTWH(x + 2, barY, w - 4, barH),
            const Radius.circular(3));
        canvas.drawRRect(rrect, barPaint);

        // Task name on bar
        _drawText(
          canvas,
          task.name,
          const TextStyle(
              fontSize: 9, color: Colors.white, fontWeight: FontWeight.w500),
          Offset(x + 6, barY + barH / 2),
          maxWidth: w - 8,
        );
      }
    }
    canvas.restore();
  }

  void _paintTeamPlannerChips(Canvas canvas, Size size) {
    final chipPaint = Paint()..color = _taskBarColor;

    canvas.save();
    canvas.clipRect(Rect.fromLTWH(
        labelWidth, headerHeight,
        size.width - labelWidth, size.height - headerHeight));

    for (int i = 0; i < members.length; i++) {
      final member = members[i];
      final y = headerHeight + i * rowHeight - scrollY;
      if (y + rowHeight < headerHeight || y > size.height) continue;

      // Day-off shading for this member
      _paintDayOffCells(canvas, size, member.id, i);

      // Tasks assigned to this member
      final memberTasks =
          tasks.where((t) => t.resourceId == member.id).toList();

      double chipY = y + 3;
      for (final task in memberTasks) {
        if (task.startDate == null || task.finishDate == null) continue;
        final startCol =
            dayIndexForDate(task.startDate!, windowStart, windowEnd);
        final endCol =
            dayIndexForDate(task.finishDate!, windowStart, windowEnd);
        final visStart = startCol ?? 0;
        final visEnd = endCol ?? (totalDays - 1);

        final x = labelWidth + visStart * dayWidth - scrollX;
        final w = (visEnd - visStart + 1) * dayWidth;
        const chipH = 14.0;

        if (chipY + chipH > y + rowHeight - 3) break; // no more room in row

        final rrect = RRect.fromRectAndRadius(
            Rect.fromLTWH(x + 1, chipY, w - 2, chipH),
            const Radius.circular(2));
        canvas.drawRRect(rrect, chipPaint);
        _drawText(
          canvas,
          task.name,
          const TextStyle(fontSize: 8, color: Colors.white),
          Offset(x + 3, chipY + chipH / 2),
          maxWidth: w - 6,
        );
        chipY += chipH + 2;
      }
    }
    canvas.restore();
  }

  void _drawText(Canvas canvas, String text, TextStyle style, Offset position,
      {TextAlign textAlign = TextAlign.left, double maxWidth = 200}) {
    final tp = TextPainter(
      text: TextSpan(text: text, style: style),
      textDirection: TextDirection.ltr,
      textAlign: textAlign,
      maxLines: 1,
      ellipsis: '…',
    )..layout(maxWidth: maxWidth);

    final dx = textAlign == TextAlign.center
        ? position.dx - tp.width / 2
        : position.dx;
    tp.paint(canvas, Offset(dx, position.dy - tp.height / 2));
  }

  @override
  bool shouldRepaint(ChartPainter old) =>
      old.scrollX != scrollX ||
      old.scrollY != scrollY ||
      old.tasks != tasks ||
      old.members != members ||
      old.windowStart != windowStart ||
      old.windowEnd != windowEnd;
}
```

- [ ] **Step 4: Run tests**

```bash
cd app && flutter test test/widgets/chart_painter_test.dart
```

Expected: PASS (4 tests).

- [ ] **Step 5: Commit**

```bash
git -C .. add app/lib/widgets/chart_painter.dart app/test/widgets/chart_painter_test.dart
git -C .. commit -m "feat: add ChartPainter with grid, headers, Gantt bars, Team Planner chips"
```

---

## Task 9: ChartWidget — Scroll Management

**Files:**
- Create: `app/lib/widgets/chart_widget.dart`

- [ ] **Step 1: Create ChartWidget**

Create `app/lib/widgets/chart_widget.dart`:

```dart
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:project_manage/models/days_off.dart';
import 'package:project_manage/models/resource.dart';
import 'package:project_manage/models/task.dart';
import 'chart_painter.dart';

class ChartWidget extends StatefulWidget {
  final ChartMode mode;
  final List<Task> tasks;
  final List<Resource> members;
  final Map<String, DaysOff> daysOff;
  final DateTime windowStart;
  final DateTime windowEnd;

  const ChartWidget({
    super.key,
    required this.mode,
    required this.tasks,
    required this.members,
    required this.daysOff,
    required this.windowStart,
    required this.windowEnd,
  });

  @override
  State<ChartWidget> createState() => _ChartWidgetState();
}

class _ChartWidgetState extends State<ChartWidget> {
  double _scrollX = 0;
  double _scrollY = 0;
  static const double _dayWidth = 32.0;
  static const double _rowHeight = 36.0;
  static const double _headerHeight = 48.0;
  static const double _labelWidth = 120.0;

  double get _maxScrollX {
    final totalW =
        (widget.windowEnd.difference(widget.windowStart).inDays + 1) *
            _dayWidth;
    return (totalW - 400).clamp(0, double.infinity);
  }

  double _maxScrollY(BoxConstraints constraints) {
    final rows = widget.mode == ChartMode.gantt
        ? widget.tasks.length
        : widget.members.length;
    final totalH = rows * _rowHeight;
    return (totalH - (constraints.maxHeight - _headerHeight))
        .clamp(0, double.infinity);
  }

  void _onPanUpdate(DragUpdateDetails details) {
    setState(() {
      _scrollX = (_scrollX - details.delta.dx).clamp(0, _maxScrollX);
    });
  }

  void _onVerticalPanUpdate(DragUpdateDetails details) {
    setState(() {
      // vertical handled by constraints — captured separately
    });
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, constraints) {
      return Listener(
        onPointerSignal: (event) {
          if (event is PointerScrollEvent) {
            setState(() {
              _scrollX = (_scrollX + event.scrollDelta.dx)
                  .clamp(0, _maxScrollX);
              _scrollY = (_scrollY + event.scrollDelta.dy)
                  .clamp(0, _maxScrollY(constraints));
            });
          }
        },
        child: GestureDetector(
          onPanUpdate: (details) {
            setState(() {
              _scrollX =
                  (_scrollX - details.delta.dx).clamp(0, _maxScrollX);
              _scrollY = (_scrollY - details.delta.dy)
                  .clamp(0, _maxScrollY(constraints));
            });
          },
          child: CustomPaint(
            size: Size(constraints.maxWidth, constraints.maxHeight),
            painter: ChartPainter(
              mode: widget.mode,
              tasks: widget.tasks,
              members: widget.members,
              daysOff: widget.daysOff,
              windowStart: widget.windowStart,
              windowEnd: widget.windowEnd,
              scrollX: _scrollX,
              scrollY: _scrollY,
              today: DateTime.now(),
            ),
          ),
        ),
      );
    });
  }
}
```

- [ ] **Step 2: Verify compile**

```bash
cd app && flutter analyze lib/widgets/
```

Expected: No errors.

- [ ] **Step 3: Commit**

```bash
git -C .. add app/lib/widgets/chart_widget.dart
git -C .. commit -m "feat: add ChartWidget with pan and scroll wheel support"
```

---

## Task 10: FilterBar Widget

**Files:**
- Create: `app/lib/widgets/filter_bar.dart`

- [ ] **Step 1: Create FilterBar**

Create `app/lib/widgets/filter_bar.dart`:

```dart
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/project_provider.dart';

class FilterBar extends StatelessWidget {
  const FilterBar({super.key});

  String _formatWindow(DateTime start, DateTime end) {
    String _m(DateTime d) =>
        '${d.day} ${_monthAbbr(d.month)} ${d.year}';
    return '${_m(start)} – ${_m(end)}';
  }

  String _monthAbbr(int month) {
    const months = [
      'Jan','Feb','Mar','Apr','May','Jun',
      'Jul','Aug','Sep','Oct','Nov','Dec'
    ];
    return months[month - 1];
  }

  @override
  Widget build(BuildContext context) {
    return Consumer<ProjectProvider>(
      builder: (context, provider, _) {
        return Container(
          height: 36,
          color: Theme.of(context).colorScheme.surfaceContainerHighest,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              IconButton(
                icon: const Icon(Icons.chevron_left, size: 18),
                onPressed: () => provider.shiftFilter(-1),
                tooltip: 'Previous week',
              ),
              Text(
                _formatWindow(
                    provider.filterWindowStart, provider.filterWindowEnd),
                style: Theme.of(context).textTheme.bodySmall,
              ),
              IconButton(
                icon: const Icon(Icons.chevron_right, size: 18),
                onPressed: () => provider.shiftFilter(1),
                tooltip: 'Next week',
              ),
              const SizedBox(width: 8),
              TextButton(
                onPressed: provider.resetFilterToCurrentWeek,
                child: const Text('Today', style: TextStyle(fontSize: 12)),
              ),
            ],
          ),
        );
      },
    );
  }
}
```

- [ ] **Step 2: Verify compile**

```bash
cd app && flutter analyze lib/widgets/filter_bar.dart
```

Expected: No errors.

- [ ] **Step 3: Commit**

```bash
git -C .. add app/lib/widgets/filter_bar.dart
git -C .. commit -m "feat: add FilterBar widget with prev/next/today navigation"
```

---

## Task 11: ClaudeService

**Files:**
- Create: `app/lib/services/claude_service.dart`
- Create: `app/test/services/claude_service_test.dart`

- [ ] **Step 1: Write failing test for context building**

Create `app/test/services/claude_service_test.dart`:

```dart
import 'package:flutter_test/flutter_test.dart';
import 'package:project_manage/models/task.dart';
import 'package:project_manage/models/resource.dart';
import 'package:project_manage/services/claude_service.dart';

void main() {
  group('ClaudeService.buildContext', () {
    test('includes project name', () {
      final context = ClaudeService.buildContext(
        projectName: 'Alpha Project',
        windowStart: DateTime(2026, 3, 16),
        windowEnd: DateTime(2026, 4, 13),
        tasks: [],
        members: [],
      );
      expect(context, contains('Alpha Project'));
    });

    test('excludes backup resources', () {
      final members = [
        Resource(
          id: 'r1', projectId: 'p1', name: 'Alice',
          type: ResourceType.member,
          isEnterprise: false, isGeneric: false, taskIds: [],
        ),
        Resource(
          id: 'r2', projectId: 'p1', name: 'BackupSlot',
          type: ResourceType.backup,
          isEnterprise: false, isGeneric: false, taskIds: [],
        ),
      ];
      final context = ClaudeService.buildContext(
        projectName: 'Test',
        windowStart: DateTime(2026, 3, 16),
        windowEnd: DateTime(2026, 4, 13),
        tasks: [],
        members: members,
      );
      expect(context, contains('Alice'));
      expect(context, isNot(contains('BackupSlot')));
    });
  });
}
```

- [ ] **Step 2: Run to verify fails**

```bash
cd app && flutter test test/services/claude_service_test.dart
```

Expected: FAIL — file not found.

- [ ] **Step 3: Create ClaudeService**

Create `app/lib/services/claude_service.dart`:

```dart
import 'dart:convert';
import 'dart:io';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;
import 'package:url_launcher/url_launcher.dart';
import '../models/task.dart';
import '../models/resource.dart';

class ClaudeService {
  static const _storage = FlutterSecureStorage();
  static const _apiKeyStorageKey = 'claude_api_key';
  static const _apiUrl =
      'https://api.anthropic.com/v1/messages';
  static const _model = 'claude-sonnet-4-6';

  // In-memory conversation history (session only)
  final List<Map<String, String>> _history = [];

  /// Returns true if an API key is saved.
  Future<bool> get isAuthenticated async {
    final key = await _storage.read(key: _apiKeyStorageKey);
    return key != null && key.isNotEmpty;
  }

  /// Saves [apiKey] securely.
  Future<void> saveApiKey(String apiKey) async {
    await _storage.write(key: _apiKeyStorageKey, value: apiKey);
  }

  /// Clears the saved API key.
  Future<void> clearApiKey() async {
    await _storage.delete(key: _apiKeyStorageKey);
    _history.clear();
  }

  /// Opens the Anthropic console in the browser so the user can get their key.
  Future<void> openApiKeyPage() async {
    final uri = Uri.parse('https://console.anthropic.com/settings/keys');
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
  }

  /// Builds the system prompt context from current filtered project data.
  /// Only includes [members] (not backup resources).
  static String buildContext({
    required String projectName,
    required DateTime windowStart,
    required DateTime windowEnd,
    required List<Task> tasks,
    required List<Resource> members,
  }) {
    final buf = StringBuffer();
    buf.writeln('You are a project management assistant.');
    buf.writeln('Project: $projectName');
    buf.writeln(
        'Showing: ${windowStart.toIso8601String().substring(0, 10)} '
        'to ${windowEnd.toIso8601String().substring(0, 10)}');
    buf.writeln();

    final actualMembers = members.where((r) => r.isMember).toList();
    if (actualMembers.isNotEmpty) {
      buf.writeln('Team members: ${actualMembers.map((r) => r.name).join(', ')}');
    }

    if (tasks.isNotEmpty) {
      buf.writeln();
      buf.writeln('Tasks in window:');
      for (final t in tasks) {
        final start = t.startDate?.toIso8601String().substring(0, 10) ?? '-';
        final end = t.finishDate?.toIso8601String().substring(0, 10) ?? '-';
        final pct = t.percentComplete ?? 0;
        final assignee = actualMembers
            .where((r) => r.id == t.resourceId)
            .map((r) => r.name)
            .firstOrNull ?? 'Unassigned';
        buf.writeln(
            '- ${t.name} [$start → $end, $pct%, $assignee]');
      }
    }

    return buf.toString();
  }

  /// Sends [userMessage] to Claude with the project context as system prompt.
  /// Returns Claude's reply or throws on error.
  Future<String> sendMessage({
    required String userMessage,
    required String systemContext,
  }) async {
    final apiKey = await _storage.read(key: _apiKeyStorageKey);
    if (apiKey == null || apiKey.isEmpty) {
      throw Exception('No API key configured');
    }

    _history.add({'role': 'user', 'content': userMessage});

    final body = jsonEncode({
      'model': _model,
      'max_tokens': 1024,
      'system': systemContext,
      'messages': _history,
    });

    final response = await http.post(
      Uri.parse(_apiUrl),
      headers: {
        'x-api-key': apiKey,
        'anthropic-version': '2023-06-01',
        'content-type': 'application/json',
      },
      body: body,
    );

    if (response.statusCode != 200) {
      _history.removeLast(); // remove failed message
      throw Exception(
          'Claude API error ${response.statusCode}: ${response.body}');
    }

    final data = jsonDecode(response.body) as Map<String, dynamic>;
    final reply =
        (data['content'] as List).first['text'] as String;

    _history.add({'role': 'assistant', 'content': reply});
    return reply;
  }

  void clearHistory() => _history.clear();
}
```

- [ ] **Step 4: Run tests**

```bash
cd app && flutter test test/services/claude_service_test.dart
```

Expected: PASS (2 tests).

- [ ] **Step 5: Commit**

```bash
git -C .. add app/lib/services/claude_service.dart app/test/services/claude_service_test.dart
git -C .. commit -m "feat: add ClaudeService with API key auth and context builder"
```

---

## Task 12: ChatPanel Widget

**Files:**
- Create: `app/lib/widgets/chat_panel.dart`

- [ ] **Step 1: Create ChatPanel**

Create `app/lib/widgets/chat_panel.dart`:

```dart
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/project_provider.dart';
import '../services/claude_service.dart';

class ChatMessage {
  final String text;
  final bool isUser;
  ChatMessage({required this.text, required this.isUser});
}

class ChatPanel extends StatefulWidget {
  const ChatPanel({super.key});

  @override
  State<ChatPanel> createState() => _ChatPanelState();
}

class _ChatPanelState extends State<ChatPanel> {
  final _service = ClaudeService();
  final _controller = TextEditingController();
  final _scrollController = ScrollController();
  final List<ChatMessage> _messages = [];
  bool _isAuthenticated = false;
  bool _isSending = false;
  final _apiKeyController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _checkAuth();
  }

  Future<void> _checkAuth() async {
    final auth = await _service.isAuthenticated;
    if (mounted) setState(() => _isAuthenticated = auth);
  }

  @override
  void dispose() {
    _controller.dispose();
    _scrollController.dispose();
    _apiKeyController.dispose();
    super.dispose();
  }

  Future<void> _showApiKeyDialog() async {
    _apiKeyController.clear();
    await showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Connect to Claude'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
                'Enter your Anthropic API key. '
                'You can find it at console.anthropic.com.',
                style: TextStyle(fontSize: 13)),
            const SizedBox(height: 12),
            TextField(
              controller: _apiKeyController,
              obscureText: true,
              decoration: const InputDecoration(
                labelText: 'API Key',
                hintText: 'sk-ant-...',
                border: OutlineInputBorder(),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () async {
              await _service.openApiKeyPage();
            },
            child: const Text('Get Key'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () async {
              final key = _apiKeyController.text.trim();
              if (key.isNotEmpty) {
                await _service.saveApiKey(key);
                if (mounted) {
                  Navigator.pop(ctx);
                  setState(() => _isAuthenticated = true);
                }
              }
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
  }

  Future<void> _send() async {
    final text = _controller.text.trim();
    if (text.isEmpty || _isSending) return;

    final provider = context.read<ProjectProvider>();
    final systemContext = ClaudeService.buildContext(
      projectName: provider.currentProject?.name ?? 'Project',
      windowStart: provider.filterWindowStart,
      windowEnd: provider.filterWindowEnd,
      tasks: provider.filteredTasks,
      members: provider.currentResources,
    );

    setState(() {
      _messages.add(ChatMessage(text: text, isUser: true));
      _isSending = true;
    });
    _controller.clear();
    _scrollToBottom();

    try {
      final reply = await _service.sendMessage(
        userMessage: text,
        systemContext: systemContext,
      );
      if (mounted) {
        setState(() {
          _messages.add(ChatMessage(text: reply, isUser: false));
        });
        _scrollToBottom();
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _messages.add(ChatMessage(
              text: 'Error: ${e.toString()}', isUser: false));
        });
      }
    } finally {
      if (mounted) setState(() => _isSending = false);
    }
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeOut,
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 300,
      decoration: BoxDecoration(
        border: Border(
          left: BorderSide(color: Theme.of(context).dividerColor),
        ),
        color: Theme.of(context).colorScheme.surface,
      ),
      child: Column(
        children: [
          _buildHeader(),
          if (!_isAuthenticated)
            _buildConnectPrompt()
          else ...[
            Expanded(child: _buildMessageList()),
            _buildInput(),
          ],
        ],
      ),
    );
  }

  Widget _buildHeader() {
    return Container(
      height: 48,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceContainerHighest,
        border: Border(
            bottom: BorderSide(color: Theme.of(context).dividerColor)),
      ),
      child: Row(
        children: [
          Icon(Icons.smart_toy,
              size: 18,
              color: Theme.of(context).colorScheme.primary),
          const SizedBox(width: 8),
          const Text('Claude',
              style:
                  TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
          const Spacer(),
          if (_isAuthenticated)
            IconButton(
              icon: const Icon(Icons.logout, size: 16),
              onPressed: () async {
                await _service.clearApiKey();
                setState(() {
                  _isAuthenticated = false;
                  _messages.clear();
                });
              },
              tooltip: 'Disconnect',
            ),
        ],
      ),
    );
  }

  Widget _buildConnectPrompt() {
    return Expanded(
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.link_off,
                  size: 48,
                  color: Theme.of(context).colorScheme.outline),
              const SizedBox(height: 16),
              const Text('Connect Claude to ask questions\nabout this project',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 13)),
              const SizedBox(height: 16),
              FilledButton.icon(
                onPressed: _showApiKeyDialog,
                icon: const Icon(Icons.key, size: 16),
                label: const Text('Connect'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildMessageList() {
    if (_messages.isEmpty) {
      return const Center(
        child: Text('Ask Claude about your project',
            style: TextStyle(fontSize: 12, color: Colors.grey)),
      );
    }
    return ListView.builder(
      controller: _scrollController,
      padding: const EdgeInsets.all(8),
      itemCount: _messages.length,
      itemBuilder: (_, i) => _MessageBubble(message: _messages[i]),
    );
  }

  Widget _buildInput() {
    return Container(
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        border: Border(
            top: BorderSide(color: Theme.of(context).dividerColor)),
      ),
      child: Row(
        children: [
          Expanded(
            child: TextField(
              controller: _controller,
              minLines: 1,
              maxLines: 3,
              style: const TextStyle(fontSize: 13),
              decoration: const InputDecoration(
                hintText: 'Ask about this project…',
                hintStyle: TextStyle(fontSize: 13),
                border: OutlineInputBorder(),
                contentPadding:
                    EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                isDense: true,
              ),
              onSubmitted: (_) => _send(),
            ),
          ),
          const SizedBox(width: 8),
          IconButton(
            icon: _isSending
                ? const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2))
                : const Icon(Icons.send, size: 18),
            onPressed: _isSending ? null : _send,
          ),
        ],
      ),
    );
  }
}

class _MessageBubble extends StatelessWidget {
  final ChatMessage message;
  const _MessageBubble({required this.message});

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment:
          message.isUser ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 3),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
        constraints: const BoxConstraints(maxWidth: 240),
        decoration: BoxDecoration(
          color: message.isUser
              ? Theme.of(context).colorScheme.primaryContainer
              : Theme.of(context).colorScheme.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Text(message.text, style: const TextStyle(fontSize: 12)),
      ),
    );
  }
}
```

- [ ] **Step 2: Verify compile**

```bash
cd app && flutter analyze lib/widgets/chat_panel.dart
```

Expected: No errors.

- [ ] **Step 3: Commit**

```bash
git -C .. add app/lib/widgets/chat_panel.dart
git -C .. commit -m "feat: add ChatPanel widget with API key auth and message history"
```

---

## Task 13: ExportService

**Files:**
- Create: `app/lib/services/export_service.dart`
- Create: `app/test/services/export_service_test.dart`

- [ ] **Step 1: Write failing tests**

Create `app/test/services/export_service_test.dart`:

```dart
import 'package:flutter_test/flutter_test.dart';
import 'package:project_manage/models/resource.dart';
import 'package:project_manage/models/task.dart';
import 'package:project_manage/services/export_service.dart';

void main() {
  group('ExportService', () {
    final members = [
      Resource(
        id: 'r1', projectId: 'p1', name: 'Alice',
        type: ResourceType.member,
        isEnterprise: false, isGeneric: false, taskIds: [],
      ),
      Resource(
        id: 'r2', projectId: 'p1', name: 'BackupSlot',
        type: ResourceType.backup,
        isEnterprise: false, isGeneric: false, taskIds: [],
      ),
    ];

    final tasks = [
      Task(
        id: 't1', projectId: 'p1', name: 'Design Phase',
        durationDays: 3,
        startDate: DateTime(2026, 3, 23),
        finishDate: DateTime(2026, 3, 25),
        resourceId: 'r1',
        constraintType: TaskConstraint.asSoonAsPossible,
        type: TaskType.fixedUnits,
        isMilestone: false, isSummary: false, isCritical: false,
      ),
    ];

    test('task list HTML contains member name but not backup', () {
      final html = ExportService.buildTaskListHtml(
        projectName: 'Alpha',
        windowStart: DateTime(2026, 3, 16),
        windowEnd: DateTime(2026, 4, 13),
        tasks: tasks,
        members: members,
      );
      expect(html, contains('Alice'));
      expect(html, contains('Design Phase'));
      expect(html, isNot(contains('BackupSlot')));
    });

    test('task list HTML is valid HTML structure', () {
      final html = ExportService.buildTaskListHtml(
        projectName: 'Test',
        windowStart: DateTime(2026, 3, 16),
        windowEnd: DateTime(2026, 4, 13),
        tasks: [],
        members: [],
      );
      expect(html, contains('<!DOCTYPE html>'));
      expect(html, contains('<table'));
      expect(html, contains('</html>'));
    });
  });
}
```

- [ ] **Step 2: Run to verify fails**

```bash
cd app && flutter test test/services/export_service_test.dart
```

Expected: FAIL — file not found.

- [ ] **Step 3: Create ExportService**

Create `app/lib/services/export_service.dart`:

```dart
import '../models/task.dart';
import '../models/resource.dart';

class ExportService {
  static const _css = '''
    body { font-family: Arial, sans-serif; font-size: 12px; margin: 20px; }
    h1 { font-size: 16px; margin-bottom: 4px; }
    .subtitle { color: #666; font-size: 11px; margin-bottom: 16px; }
    table { border-collapse: collapse; width: 100%; margin-bottom: 24px; }
    th { background: #f0f0f0; padding: 6px 8px; text-align: left;
         border: 1px solid #ccc; font-size: 11px; }
    td { padding: 5px 8px; border: 1px solid #e0e0e0; font-size: 11px; }
    tr:nth-child(even) { background: #fafafa; }
    h2 { font-size: 13px; margin: 16px 0 6px; color: #333; }
    @media print { body { margin: 10px; } }
  ''';

  static String _wrap(String title, String body) => '''
<!DOCTYPE html>
<html lang="en">
<head>
  <meta charset="UTF-8">
  <title>$title</title>
  <style>$_css</style>
</head>
<body>
$body
</body>
</html>''';

  static String _fmt(DateTime? d) =>
      d == null ? '-' : '${d.day}/${d.month}/${d.year}';

  /// Builds an HTML task list grouped by member (excludes backup resources).
  static String buildTaskListHtml({
    required String projectName,
    required DateTime windowStart,
    required DateTime windowEnd,
    required List<Task> tasks,
    required List<Resource> members,
  }) {
    final buf = StringBuffer();
    buf.writeln('<h1>$projectName — Task List</h1>');
    buf.writeln('<div class="subtitle">Period: '
        '${_fmt(windowStart)} – ${_fmt(windowEnd)}</div>');

    final actualMembers = members.where((r) => r.isMember).toList();
    if (actualMembers.isEmpty) {
      buf.writeln('<p>No members found.</p>');
    }

    for (final member in actualMembers) {
      final memberTasks =
          tasks.where((t) => t.resourceId == member.id).toList();
      buf.writeln('<h2>${member.name}</h2>');
      buf.writeln('<table>');
      buf.writeln(
          '<tr><th>Task</th><th>Start</th><th>Finish</th>'
          '<th>Duration</th><th>% Done</th></tr>');
      if (memberTasks.isEmpty) {
        buf.writeln(
            '<tr><td colspan="5" style="color:#999">No tasks in this period</td></tr>');
      }
      for (final t in memberTasks) {
        buf.writeln('<tr>'
            '<td>${t.name}</td>'
            '<td>${_fmt(t.startDate)}</td>'
            '<td>${_fmt(t.finishDate)}</td>'
            '<td>${t.durationDays}d</td>'
            '<td>${t.percentComplete ?? 0}%</td>'
            '</tr>');
      }
      buf.writeln('</table>');
    }

    return _wrap('$projectName — Task List', buf.toString());
  }

  /// Builds a simple HTML Gantt-style table for the filtered window.
  static String buildGanttHtml({
    required String projectName,
    required DateTime windowStart,
    required DateTime windowEnd,
    required List<Task> tasks,
    required List<Resource> members,
  }) {
    final totalDays = windowEnd.difference(windowStart).inDays + 1;
    final memberMap = {for (final r in members) r.id: r.name};

    final buf = StringBuffer();
    buf.writeln('<h1>$projectName — Gantt Chart</h1>');
    buf.writeln('<div class="subtitle">Period: '
        '${_fmt(windowStart)} – ${_fmt(windowEnd)}</div>');
    buf.writeln('<table>');

    // Header row
    buf.write('<tr><th>Task</th><th>Who</th>');
    for (int i = 0; i < totalDays; i++) {
      final d = windowStart.add(Duration(days: i));
      final isWeekend =
          d.weekday == DateTime.saturday || d.weekday == DateTime.sunday;
      final style =
          isWeekend ? ' style="background:#e8edf5;color:#888"' : '';
      buf.write('<th$style>${d.day}</th>');
    }
    buf.writeln('</tr>');

    // Task rows
    for (final task in tasks) {
      buf.write('<tr>');
      buf.write('<td>${task.name}</td>');
      buf.write('<td>${memberMap[task.resourceId] ?? '-'}</td>');
      for (int i = 0; i < totalDays; i++) {
        final d = windowStart.add(Duration(days: i));
        final inTask = task.startDate != null &&
            task.finishDate != null &&
            !d.isBefore(task.startDate!) &&
            !d.isAfter(task.finishDate!);
        final isWeekend =
            d.weekday == DateTime.saturday || d.weekday == DateTime.sunday;
        if (inTask) {
          buf.write('<td style="background:#4f8ef7"></td>');
        } else if (isWeekend) {
          buf.write('<td style="background:#e8edf5"></td>');
        } else {
          buf.write('<td></td>');
        }
      }
      buf.writeln('</tr>');
    }

    buf.writeln('</table>');
    return _wrap('$projectName — Gantt', buf.toString());
  }

  /// Builds a Team Planner HTML table.
  static String buildTeamPlannerHtml({
    required String projectName,
    required DateTime windowStart,
    required DateTime windowEnd,
    required List<Task> tasks,
    required List<Resource> members,
  }) {
    final totalDays = windowEnd.difference(windowStart).inDays + 1;
    final actualMembers = members.where((r) => r.isMember).toList();

    final buf = StringBuffer();
    buf.writeln('<h1>$projectName — Team Planner</h1>');
    buf.writeln('<div class="subtitle">Period: '
        '${_fmt(windowStart)} – ${_fmt(windowEnd)}</div>');
    buf.writeln('<table>');

    // Header
    buf.write('<tr><th>Member</th>');
    for (int i = 0; i < totalDays; i++) {
      final d = windowStart.add(Duration(days: i));
      final isWeekend =
          d.weekday == DateTime.saturday || d.weekday == DateTime.sunday;
      final style =
          isWeekend ? ' style="background:#e8edf5;color:#888"' : '';
      buf.write('<th$style>${d.day}</th>');
    }
    buf.writeln('</tr>');

    // Member rows
    for (final member in actualMembers) {
      final memberTasks =
          tasks.where((t) => t.resourceId == member.id).toList();
      buf.write('<tr><td>${member.name}</td>');
      for (int i = 0; i < totalDays; i++) {
        final d = windowStart.add(Duration(days: i));
        final dayTasks = memberTasks.where((t) =>
            t.startDate != null &&
            t.finishDate != null &&
            !d.isBefore(t.startDate!) &&
            !d.isAfter(t.finishDate!)).toList();
        final isWeekend =
            d.weekday == DateTime.saturday || d.weekday == DateTime.sunday;
        if (dayTasks.isNotEmpty) {
          final names = dayTasks.map((t) => t.name).join(', ');
          buf.write(
              '<td style="background:#4f8ef7;color:white;font-size:9px">'
              '$names</td>');
        } else if (isWeekend) {
          buf.write('<td style="background:#e8edf5"></td>');
        } else {
          buf.write('<td></td>');
        }
      }
      buf.writeln('</tr>');
    }

    buf.writeln('</table>');
    return _wrap('$projectName — Team Planner', buf.toString());
  }
}
```

- [ ] **Step 4: Run tests**

```bash
cd app && flutter test test/services/export_service_test.dart
```

Expected: PASS (2 tests).

- [ ] **Step 5: Commit**

```bash
git -C .. add app/lib/services/export_service.dart app/test/services/export_service_test.dart
git -C .. commit -m "feat: add ExportService generating task list, Gantt, and Team Planner HTML"
```

---

## Task 14: Rebuild ProjectViewerScreen

**Files:**
- Modify: `app/lib/screens/project_viewer_screen.dart`

This task replaces the current 3-tab layout with the new 4-tab layout (Gantt, Team Planner, Tasks, Resources) plus FilterBar, ChatPanel, and Export button.

- [ ] **Step 1: Rewrite ProjectViewerScreen**

Replace the entire content of `app/lib/screens/project_viewer_screen.dart` with:

```dart
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/project_provider.dart';
import '../models/task.dart';
import '../models/resource.dart';
import '../widgets/chart_widget.dart';
import '../widgets/chart_painter.dart';
import '../widgets/filter_bar.dart';
import '../widgets/chat_panel.dart';
import '../services/export_service.dart';
import 'dart:io';

String _formatDate(DateTime date) =>
    '${date.day}/${date.month}/${date.year}';

String _resourceTypeToString(ResourceType type) {
  switch (type) {
    case ResourceType.member:
      return 'Member';
    case ResourceType.backup:
      return 'Backup';
  }
}

class ProjectViewerScreen extends StatefulWidget {
  const ProjectViewerScreen({super.key});

  @override
  State<ProjectViewerScreen> createState() => _ProjectViewerScreenState();
}

class _ProjectViewerScreenState extends State<ProjectViewerScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 4, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Consumer<ProjectProvider>(
          builder: (context, provider, _) =>
              Text(provider.currentProject?.name ?? 'Project'),
        ),
        backgroundColor: Theme.of(context).colorScheme.inversePrimary,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () =>
              context.read<ProjectProvider>().clearCurrentProject(),
        ),
        actions: [
          PopupMenuButton<String>(
            icon: const Icon(Icons.download),
            tooltip: 'Export',
            onSelected: (value) => _export(context, value),
            itemBuilder: (_) => const [
              PopupMenuItem(
                  value: 'gantt', child: Text('Gantt Chart (HTML)')),
              PopupMenuItem(
                  value: 'team', child: Text('Team Planner (HTML)')),
              PopupMenuItem(
                  value: 'tasks', child: Text('Task List per Member (HTML)')),
            ],
          ),
        ],
        bottom: TabBar(
          controller: _tabController,
          tabs: const [
            Tab(text: 'Gantt'),
            Tab(text: 'Team Planner'),
            Tab(text: 'Tasks'),
            Tab(text: 'Resources'),
          ],
        ),
      ),
      body: Row(
        children: [
          Expanded(
            child: Column(
              children: [
                const FilterBar(),
                Expanded(
                  child: TabBarView(
                    controller: _tabController,
                    children: const [
                      _GanttTab(),
                      _TeamPlannerTab(),
                      _TasksTab(),
                      _ResourcesTab(),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const ChatPanel(),
        ],
      ),
    );
  }

  Future<void> _export(BuildContext context, String type) async {
    final provider = context.read<ProjectProvider>();
    final projectName = provider.currentProject?.name ?? 'Project';
    final tasks = provider.filteredTasks;
    final members = provider.currentResources;
    final windowStart = provider.filterWindowStart;
    final windowEnd = provider.filterWindowEnd;

    String html;
    String defaultName;
    switch (type) {
      case 'gantt':
        html = ExportService.buildGanttHtml(
            projectName: projectName,
            windowStart: windowStart,
            windowEnd: windowEnd,
            tasks: tasks,
            members: members);
        defaultName = 'gantt.html';
      case 'team':
        html = ExportService.buildTeamPlannerHtml(
            projectName: projectName,
            windowStart: windowStart,
            windowEnd: windowEnd,
            tasks: tasks,
            members: members);
        defaultName = 'team-planner.html';
      default:
        html = ExportService.buildTaskListHtml(
            projectName: projectName,
            windowStart: windowStart,
            windowEnd: windowEnd,
            tasks: tasks,
            members: members);
        defaultName = 'task-list.html';
    }

    final path = await FilePicker.platform.saveFile(
      dialogTitle: 'Save Export',
      fileName: defaultName,
      type: FileType.custom,
      allowedExtensions: ['html'],
    );

    if (path != null) {
      await File(path).writeAsString(html);
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Exported to $path')),
        );
      }
    }
  }
}

class _GanttTab extends StatelessWidget {
  const _GanttTab();

  @override
  Widget build(BuildContext context) {
    return Consumer<ProjectProvider>(
      builder: (context, provider, _) {
        final tasks = provider.filteredTasks;
        if (tasks.isEmpty) {
          return const Center(child: Text('No tasks in this period'));
        }
        return ChartWidget(
          mode: ChartMode.gantt,
          tasks: tasks,
          members: provider.currentResources
              .where((r) => r.isMember)
              .toList(),
          daysOff: provider.currentDaysOff,
          windowStart: provider.filterWindowStart,
          windowEnd: provider.filterWindowEnd,
        );
      },
    );
  }
}

class _TeamPlannerTab extends StatelessWidget {
  const _TeamPlannerTab();

  @override
  Widget build(BuildContext context) {
    return Consumer<ProjectProvider>(
      builder: (context, provider, _) {
        final members = provider.currentResources;
        if (members.isEmpty) {
          return const Center(child: Text('No resources in this project'));
        }
        return ChartWidget(
          mode: ChartMode.teamPlanner,
          tasks: provider.filteredTasks,
          members: members.where((r) => r.isMember).toList(),
          daysOff: provider.currentDaysOff,
          windowStart: provider.filterWindowStart,
          windowEnd: provider.filterWindowEnd,
        );
      },
    );
  }
}

class _TasksTab extends StatelessWidget {
  const _TasksTab();

  @override
  Widget build(BuildContext context) {
    return Consumer<ProjectProvider>(
      builder: (context, provider, _) {
        final tasks = provider.filteredTasks;
        if (tasks.isEmpty) {
          return const Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.task_alt, size: 64, color: Colors.grey),
                SizedBox(height: 16),
                Text('No tasks in this period'),
              ],
            ),
          );
        }
        return ListView.builder(
          itemCount: tasks.length,
          itemBuilder: (context, index) =>
              _TaskTile(task: tasks[index]),
        );
      },
    );
  }
}

class _TaskTile extends StatelessWidget {
  final Task task;
  const _TaskTile({required this.task});

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      child: ListTile(
        leading: CircleAvatar(
          backgroundColor: task.isMilestone
              ? Colors.amber.shade100
              : Colors.blue.shade100,
          child: Icon(
            task.isMilestone ? Icons.flag : Icons.task,
            color: task.isMilestone ? Colors.amber : Colors.blue,
            size: 20,
          ),
        ),
        title: Text(task.name),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (task.startDate != null)
              Text('Start: ${_formatDate(task.startDate!)}'),
            if (task.finishDate != null)
              Text('Finish: ${_formatDate(task.finishDate!)}'),
            const SizedBox(height: 4),
            LinearProgressIndicator(
              value: (task.percentComplete ?? 0) / 100,
              minHeight: 4,
            ),
          ],
        ),
        trailing: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Text(
              '${task.percentComplete ?? 0}%',
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
            Text(
              '${task.durationDays}d',
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
        ),
      ),
    );
  }
}

class _ResourcesTab extends StatelessWidget {
  const _ResourcesTab();

  @override
  Widget build(BuildContext context) {
    return Consumer<ProjectProvider>(
      builder: (context, provider, _) {
        final resources = provider.currentResources;
        if (resources.isEmpty) {
          return const Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.people, size: 64, color: Colors.grey),
                SizedBox(height: 16),
                Text('No resources yet'),
              ],
            ),
          );
        }
        return ListView.builder(
          itemCount: resources.length,
          itemBuilder: (context, index) =>
              _ResourceTile(resource: resources[index]),
        );
      },
    );
  }
}

class _ResourceTile extends StatelessWidget {
  final Resource resource;
  const _ResourceTile({required this.resource});

  @override
  Widget build(BuildContext context) {
    final isBackup = resource.isBackup;
    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      child: ListTile(
        leading: CircleAvatar(
          backgroundColor:
              isBackup ? Colors.grey.shade100 : Colors.green.shade100,
          child: Icon(
            isBackup ? Icons.person_outline : Icons.person,
            color: isBackup ? Colors.grey : Colors.green,
            size: 20,
          ),
        ),
        title: Text(
          resource.name,
          style: isBackup
              ? const TextStyle(
                  color: Colors.grey, fontStyle: FontStyle.italic)
              : null,
        ),
        subtitle: Text('Type: ${_resourceTypeToString(resource.type)}'),
        trailing: isBackup
            ? const Chip(
                label: Text('Backup',
                    style: TextStyle(fontSize: 10)),
                padding: EdgeInsets.zero,
              )
            : null,
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;

  const _InfoRow({
    required this.icon,
    required this.label,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Icon(icon, size: 18, color: Colors.grey[600]),
          const SizedBox(width: 8),
          Text('$label: ',
              style: TextStyle(color: Colors.grey[600])),
          Text(value,
              style: const TextStyle(fontWeight: FontWeight.w500)),
        ],
      ),
    );
  }
}
```

- [ ] **Step 2: Verify compile**

```bash
cd app && flutter analyze
```

Expected: No errors.

- [ ] **Step 3: Run the app**

```bash
cd app && flutter run -d windows
```

Verify:
- Project list loads
- Opening a project shows 4 tabs: Gantt, Team Planner, Tasks, Resources
- FilterBar appears below the tabs
- ChatPanel is visible on the right with a "Connect" button
- Export button in AppBar shows dropdown with 3 options

- [ ] **Step 4: Commit**

```bash
git -C .. add app/lib/screens/project_viewer_screen.dart
git -C .. commit -m "feat: rebuild ProjectViewerScreen with Gantt, Team Planner, FilterBar, ChatPanel, and Export"
```

---

## Task 15: Run All Tests

- [ ] **Step 1: Run full test suite**

```bash
cd app && flutter test
```

Expected: All tests pass. Fix any failures before continuing.

- [ ] **Step 2: Final compile check**

```bash
cd app && flutter analyze
```

Expected: No errors.

- [ ] **Step 3: Final commit**

```bash
git -C .. add -A
git -C .. commit -m "feat: complete project manager redesign — Gantt, Team Planner, filter, chat, export"
```
