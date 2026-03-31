# Project Management Application

An offline-first Flutter application for managing projects with Microsoft Project file support and AI agent integration.

## Features

- [x] Open Microsoft Project XML files (.xml)
- [x] View project tasks and resources
- [x] Create new projects
- [x] Delete projects
- [x] AI agent integration via MCP
- [x] Offline-first functionality with Hive storage
- [ ] Microsoft Project binary (.mpp) file support
- [ ] Task editing and creation in UI
- [ ] Resource management in UI
- [ ] Gantt chart view
- [ ] Export projects to XML

## Project Structure

```
project_manage/
├── CLAUDE.md              # Project documentation and AI agent instructions
├── README.md              # This file
├── .claude/
│   └── skills/
│       └── project-manage.md  # AI agent skill definition
└── app/                   # Flutter application
    ├── lib/
    │   ├── main.dart              # App entry point
    │   ├── models/               # Data models
    │   │   ├── project.dart
    │   │   ├── task.dart
    │   │   ├── resource.dart
    │   │   └── assignment.dart
    │   ├── providers/            # State management
    │   │   └── project_provider.dart
    │   ├── services/             # Business logic
    │   │   ├── ms_project_parser.dart     # MS Project XML parser
    │   │   ├── ai_mcp_server.dart        # MCP server for AI
    │   │   └── project_file_manager.dart   # File manipulation
    │   ├── screens/              # UI screens
    │   │   ├── home_screen.dart
    │   │   └── project_viewer_screen.dart
    │   └── widgets/              # Reusable widgets
    ├── test/
    └── pubspec.yaml           # Flutter dependencies
```

## Getting Started

### Prerequisites

- Flutter SDK (3.10.4+)
- Dart SDK (3.10.4+)

### Running the App

```bash
cd app
flutter pub get
flutter run -d windows
```

### Running Tests

```bash
cd app
flutter test
```

## AI Agent Integration

This project includes an AI Agent skill that enables:
- Reading and writing Microsoft Project files directly
- Creating, updating, and deleting tasks
- Managing project resources
- Analyzing project statistics

The skill definition is at `.claude/skills/project-manage.md`.

### MCP Server Methods

The `AIMcpServer` class provides the following methods:

| Method | Description |
|--------|-------------|
| `list_projects` | List all available projects |
| `get_project` | Get details of a specific project |
| `get_tasks` | Get all tasks for a project |
| `get_resources` | Get all resources for a project |
| `create_task` | Create a new task |
| `update_task` | Update an existing task |
| `delete_task` | Delete a task |
| `create_resource` | Create a new resource |
| `update_resource` | Update an existing resource |
| `assign_resource` | Assign a resource to a task |
| `get_project_summary` | Get project overview and statistics |
| `get_task_dependencies` | Get task predecessor relationships |
| `get_project_statistics` | Get detailed project metrics |

## Development

### Code Organization

- **Models**: HiveObject subclasses with generated adapters for offline storage
- **Providers**: ChangeNotifier classes for state management using Provider pattern
- **Services**: Business logic including file parsing, MCP server, and file management
- **Screens**: Full-screen widgets using Material Design 3

### Adding New Features

1. Create/update model in `lib/models/`
2. Generate Hive adapters: `flutter pub run build_runner build`
3. Add service logic in `lib/services/`
4. Create/update provider in `lib/providers/`
5. Build UI in `lib/screens/` or `lib/widgets/`

## Technology Stack

| Component | Technology |
|-----------|-------------|
| Framework | Flutter |
| Language | Dart |
| State Management | Provider |
| Storage | Hive (offline-first) |
| File Parsing | XML package |
| File Picker | file_picker package |

## License

TBD
