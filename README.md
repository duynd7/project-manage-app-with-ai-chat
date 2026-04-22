# Project Management Application

An offline-first Flutter desktop app for managing Microsoft Project XML files with a built-in Claude Code terminal panel.

## Features

- [x] Open Microsoft Project XML files (.xml)
- [x] Gantt chart and Team Planner views with scrollable timeline
- [x] Tasks / Resources tabs with filtering
- [x] Export views to HTML (Gantt, Team Planner, Task List)
- [x] Light / Dark / System theme toggle
- [x] Offline-first storage (Hive)
- [x] Embedded `claude` CLI terminal panel (xterm + native PTY)
- [x] MCP server exposing project data to Claude — 13 tools (read/list/add/update/delete tasks, resources, days-off, workload, bulk update)
- [ ] Microsoft Project binary (.mpp) file support
- [ ] In-app task editing (tasks can be edited via MCP tools today)

## Architecture

```
project_manage/
├── app/                       # Flutter desktop app (Windows / macOS / Linux)
│   ├── lib/
│   │   ├── main.dart
│   │   ├── models/            # Hive-backed: Project, Task, Resource, Assignment, DaysOff
│   │   ├── providers/         # project_provider, theme_controller
│   │   ├── services/
│   │   │   ├── ms_project_parser.dart
│   │   │   ├── export_service.dart
│   │   │   ├── project_file_manager.dart
│   │   │   └── current_project_sink.dart   # shares open-project path with MCP server
│   │   ├── screens/           # home_screen, project_viewer_screen
│   │   └── widgets/           # chart, filter bar, terminal_panel (xterm/pty)
│   └── test/
├── mcp_server/                # Standalone Dart MCP stdio server
│   ├── bin/mcp_server.dart
│   └── lib/
│       ├── mcp_stdio_server.dart
│       └── project_xml_service.dart
├── scripts/                   # Python helpers for XML generation / edits
├── docs/                      # Per-project notes (kvtm, kvtm-godot, cdm, …)
├── projects/                  # Project XML files (gitignored)
└── .mcp.json                  # Points Claude Code at the compiled MCP server
```

### How the app and Claude share state

1. User opens a project in the Flutter app.
2. `CurrentProjectSink` writes the XML path to `~/.config/project_manage/current_project.txt`.
3. The embedded terminal runs `claude` — user runs `/login` themselves on first use.
4. MCP server tools default to the path from the shared state file, so Claude never needs to know or be told which project is open. Switching projects in the app requires no terminal restart.

## Getting Started

### Prerequisites
- Flutter SDK 3.10.4+
- Dart SDK 3.10.4+
- `claude` CLI on PATH (`npm install -g @anthropic-ai/claude-code`)

### Run the app
```bash
cd app
flutter pub get
flutter run -d windows   # or -d macos / -d linux
```

### Build the MCP server
```bash
cd mcp_server
dart pub get
dart compile exe bin/mcp_server.dart -o bin/mcp_server_v3.exe
```

`.mcp.json` already points Claude Code at this binary.

### Tests
```bash
cd app && flutter test
```

## MCP Tools

| Tool | Purpose |
|------|---------|
| `read_project` | Full project dump (metadata, tasks, resources) |
| `list_tasks` | Filter tasks by date, resource, status, critical, milestone, name |
| `list_resources` | All team members |
| `get_task` / `update_task` / `add_task` / `delete_task` | Task CRUD |
| `assign_task` | Assign a resource to a task |
| `bulk_update_tasks` | Batch updates in one call |
| `get_project_summary` | Stats: completion, counts, date range |
| `get_resource_workload` | Per-day load per member with gaps |
| `list_days_off` / `add_days_off` / `remove_days_off` | Holidays and personal leave |

Every tool has an optional `filePath` — omit it to use the project currently open in the app.

## Technology Stack

| Component | Tech |
|-----------|------|
| Framework | Flutter (desktop) |
| Language | Dart |
| State | Provider |
| Storage | Hive |
| XML | `xml` package |
| Terminal | `xterm` + `flutter_pty` |
| MCP protocol | JSON-RPC 2.0 over stdio (`2024-11-05`) |

## License

TBD
