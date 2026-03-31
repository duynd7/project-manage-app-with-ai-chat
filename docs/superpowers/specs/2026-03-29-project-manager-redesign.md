# Project Manager App — Redesign Spec

**Date:** 2026-03-29
**Status:** Approved for implementation

---

## Overview

A focused redesign of the Flutter project management app to support Gantt Chart and Team Planner views, simplified resource types (Member/Backup), day-level scheduling, members' days off, a Claude-connected chat panel, a 4-week filter window, and HTML export.

---

## 1. Data Model Changes

### Resource type simplification
Replace the existing `ResourceType` enum (`work`, `material`, `cost`) with:
```dart
enum ResourceType { member, backup }
```
- `member` — real team member; appears in all views and exports
- `backup` — calculation placeholder; visible in-app but excluded from exports

### Task duration
- Change `duration` from minutes (`int`) to days (`int`, renamed `durationDays`)
- `startDate` and `finishDate` remain `DateTime` (date only, time component ignored)
- Migrate existing data: divide old minutes value by 480 (8h/day) to get days

### Days off
Add a new Hive model `DaysOff` (typeId: 7):
```dart
class DaysOff {
  String resourceId;
  List<DateTime> dates; // individual dates, not ranges
}
```
- Populated at import time from MS Project XML calendar exceptions
- Stored per resource in a new `daysOff` Hive box
- Weekend days (Sat/Sun) are derived at render time, not stored

---

## 2. App Layout

**Layout A — Tabs + Right Chat Panel**

```
┌─────────────────────────────────────────────────────┐
│  AppBar: [← Back]  Project Name   [Export] [Filter] │
│  Tabs: [Gantt] [Team Planner] [Tasks] [Resources]   │
├──────────────────────────────────┬──────────────────┤
│                                  │                  │
│   Chart / List Area              │   Claude Chat    │
│   (scrollable, fills space)      │   Panel (300px)  │
│                                  │                  │
└──────────────────────────────────┴──────────────────┘
```

- Chat panel is always visible on the right (300px fixed width)
- Tabs replace the current 3-tab structure (Overview → replaced by Gantt as default)
- Filter bar sits below the tab bar, above the chart

---

## 3. Chart Rendering — Shared `ChartPainter`

Both Gantt and Team Planner use a single `ChartPainter` (`CustomPainter`) with a mode parameter.

### Column structure
- Each day = 32px wide (default); user can pinch-to-zoom to adjust
- Day header row: weekday letter + date number
- Today's column highlighted with a light accent background
- Weekends: slightly darker background (`#e8edf5`)
- Member day-off cells: noticeably darker (`#b8c8e8`)

### Gantt mode
- Each row = one task
- Left label column (120px): task name
- Task bar drawn as a rounded rectangle spanning `startDate` to `finishDate`
- Day-off shading applied based on the assigned resource's `daysOff`
- Milestone tasks rendered as a diamond icon

### Team Planner mode
- Each row = one `member` resource (Backup rows shown dimmed in-app, excluded from export)
- Left label column (100px): member name
- Tasks assigned to that member rendered as small chips within the row
- Multiple tasks on the same day stack vertically within the row height
- Member's day-off cells darkened across the full row

### Scrolling
- Horizontal: scrolls the day columns (both views scroll together)
- Vertical: scrolls rows
- Left label column is sticky (does not scroll horizontally)
- Day header row is sticky (does not scroll vertically)
- Use `InteractiveViewer` wrapping the `CustomPaint` widget

---

## 4. Filter Bar

Displayed below the tab bar, above the chart:

```
[←]  17 Mar – 13 Apr 2026  [→]   [Today]
```

- Default anchor: Monday of the current week
- Window: anchor Monday − 14 days → anchor Monday + 14 days (29 days shown)
- `[←]` / `[→]` shift the anchor by 7 days (one week)
- `[Today]` resets anchor to current week's Monday
- Filter state lives in `ProjectProvider` as `filterAnchorDate` (not persisted — resets to current week on app launch)
- Both chart views and the export respect this filter

---

## 5. Claude Chat Panel

### UI
- 300px wide, right side of `ProjectViewerScreen`
- Divider line separating it from the chart area
- Sections from top to bottom:
  - Header: "Claude" label + connection status dot
  - Message history (scrollable, fills space)
  - Text input field + Send button

### Authentication — OAuth
1. User taps **Connect** button
2. App starts a temporary `HttpServer` on a random localhost port (e.g., `http://localhost:52300/callback`)
3. App opens `https://claude.ai/oauth/authorize?redirect_uri=http://localhost:{port}/callback&...` in system browser via `url_launcher`
4. After login, Anthropic redirects to the localhost callback; the `HttpServer` captures the token, serves a "you can close this tab" page, then shuts down
5. Token stored in `flutter_secure_storage`
6. On subsequent launches, token is loaded automatically; re-auth prompt shown if expired
7. No `uni_links` needed — localhost redirect works on all platforms including Windows desktop

### Context sent per message
Only the **filtered 4-week window** data is sent as context, not the full XML:
- Project name, start/finish dates
- Tasks within the filter window (name, start, finish, assigned member, % complete)
- Members list (name, type)
- Member days off within the window

This keeps API calls lean and focused on what's visible.

### API
- Model: `claude-sonnet-4-6`
- System prompt: project context (above) + instruction to act as a project assistant
- Conversation history kept in memory for the session (not persisted to Hive)

---

## 6. Export

Triggered by an **Export** button in the AppBar. Opens a small bottom sheet:

| Option | Output |
|---|---|
| Gantt Chart | HTML file — current 4-week window, Gantt layout |
| Team Planner | HTML file — current 4-week window, Team Planner layout |
| Task list per member | HTML file — one table per member (not Backup), tasks in window |

- HTML uses inline CSS for portability
- User saves via system file picker (`file_picker` save dialog)
- Print-to-PDF from browser is the intended PDF workflow

---

## 7. New Files & Modified Files

### New files
| File | Purpose |
|---|---|
| `lib/models/days_off.dart` | `DaysOff` Hive model (typeId: 7) |
| `lib/widgets/chart_painter.dart` | Shared `CustomPainter` for Gantt + Team Planner |
| `lib/widgets/gantt_view.dart` | Gantt tab widget (wraps `ChartPainter` in Gantt mode) |
| `lib/widgets/team_planner_view.dart` | Team Planner tab widget |
| `lib/widgets/filter_bar.dart` | 4-week window filter bar |
| `lib/widgets/chat_panel.dart` | Claude chat panel widget |
| `lib/services/claude_service.dart` | Claude API calls + OAuth token management |
| `lib/services/export_service.dart` | HTML export generation |

### Modified files
| File | Change |
|---|---|
| `lib/models/resource.dart` | Replace `ResourceType` enum with `member`/`backup` |
| `lib/models/task.dart` | Rename `duration` → `durationDays`, change unit to days |
| `lib/models/project.dart` | No change needed — filter anchor lives in provider |
| `lib/providers/project_provider.dart` | Add `filterAnchorDate`, `daysOff` box, `updateFilter()` |
| `lib/screens/project_viewer_screen.dart` | New tab structure, add chat panel, filter bar |
| `lib/services/ms_project_parser.dart` | Parse calendar exceptions into `DaysOff`; parse duration in days |
| `pubspec.yaml` | Add: `url_launcher`, `flutter_secure_storage` |

---

## 8. Out of Scope

- `.mpp` binary format support (XML only)
- Task editing within the app (read-only; edits via Claude chat skill)
- Drag-to-reschedule on the chart
- Multi-project view
- Sync / cloud storage
