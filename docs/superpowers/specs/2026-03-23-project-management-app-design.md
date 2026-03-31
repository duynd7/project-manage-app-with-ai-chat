# Project Management App Design

**Date:** 2026-03-23
**Status:** Draft
**Platform:** Web (Flutter)

## Overview

An offline-first project management application built with Flutter that can open Microsoft Project XML files and provides interactive task management with a Gantt chart. The MVP focuses on core features: project import, task management, and interactive timeline visualization.

## Goals

1. Open and import Microsoft Project XML files
2. Create and manage projects with tasks and resources
3. Interactive Gantt chart with drag-and-drop task manipulation
4. Offline-first architecture with local persistence
5. Future-proof architecture for AI agent integration and collaboration features

## Architecture

### Module Structure

```
lib/
├── main.dart
├── core/
│   ├── models/           # Shared data models
│   ├── theme/           # App theming
│   ├── constants/       # Constants, configs
│   └── services/        # Hive storage service
├── features/
│   ├── project_import/  # MS Project XML import
│   │   ├── data/        # XML parsing logic
│   │   ├── models/      # Import-specific models
│   │   └── ui/          # File picker, import UI
│   ├── project_manager/ # Project CRUD, resource management
│   │   ├── models/      # Project, Task, Resource models
│   │   ├── providers/   # State management
│   │   └── ui/          # Project list, editor
│   └── timeline_view/   # Gantt chart
│       ├── models/      # Timeline-specific models
│       ├── widgets/     # Canvas-based Gantt widget
│       └── ui/          # Timeline screen
└── shared/
    └── widgets/         # Reusable UI components
```

Feature-first modular architecture: each module is self-contained with its own models, state, and UI. Features communicate through a central `ProjectProvider`.

## Data Models

### Project

```dart
@HiveType(typeId: 0)
class Project {
  @HiveField(0) String id;
  @HiveField(1) String name;
  @HiveField(2) DateTime startDate;
  @HiveField(3) DateTime endDate;
  @HiveField(4) List<Task> tasks;
  @HiveField(5) List<Resource> resources;
}
```

### Task

```dart
@HiveType(typeId: 1)
class Task {
  @HiveField(0) String id;
  @HiveField(1) String name;
  @HiveField(2) DateTime startDate;
  @HiveField(3) DateTime endDate;
  @HiveField(4) int duration; // days
  @HiveField(5) TaskStatus status;
  @HiveField(6) List<String> dependencyIds; // tasks this depends on
  @HiveField(7) String? assignedResourceId;
  @HiveField(8) int? percentComplete;
}
```

### Resource

```dart
@HiveType(typeId: 2)
class Resource {
  @HiveField(0) String id;
  @HiveField(1) String name;
  @HiveField(2) ResourceType type;
  @HiveField(3) double? maxUnits; // availability
}
```

### Enums

```dart
@HiveType(typeId: 3)
enum TaskStatus { NOT_STARTED, IN_PROGRESS, COMPLETED, DELAYED }

@HiveType(typeId: 4)
enum ResourceType { PERSON, EQUIPMENT, MATERIAL }
```

Models are immutable for predictable state updates. IDs are UUIDs generated on creation.

## State Management

Central `ProjectProvider` manages the active project state:

```dart
class ProjectProvider extends ChangeNotifier {
  List<Project> _allProjects = [];
  Project? _activeProject;

  List<Project> get allProjects => _allProjects;
  Project? get activeProject => _activeProject;

  // Project CRUD
  Future<void> createProject(Project project);
  Future<void> updateProject(Project project);
  Future<void> deleteProject(String projectId);
  Future<void> setActiveProject(String projectId);

  // Task operations
  Future<void> addTask(Task task);
  Future<void> updateTask(Task task);
  Future<void> deleteTask(String taskId);
  Future<void> updateTaskDates(String taskId, DateTime start, DateTime end);

  // Resource operations
  Future<void> addResource(Resource resource);
  Future<void> assignTaskToResource(String taskId, String resourceId);
}
```

Provider wraps Hive storage operations. All features access project data through this provider.

## Gantt Chart

Custom Canvas-based widget for interactive timeline:

```dart
class GanttChart extends StatefulWidget {
  final Project project;
  final DateTime? initialStartDate; // defaults to today - 14 days
  final DateTime? initialEndDate;   // defaults to today + 14 days
  final Function(Task, DateTime, DateTime) onTaskDateChanged;
  final Function(Task) onTaskSelected;
}
```

### Features

- Canvas rendering for performance with many tasks
- Horizontal scroll for date range, vertical scroll for task list
- Default view: 2 weeks before and after today
- Drag task bars to move (change start/end dates)
- Resize handles on task bar edges
- Draw dependency lines between tasks
- Click task to select/edit
- Grid lines for days/weeks
- Today indicator line
- "Jump to Today" button

### Interaction Flow

1. User drags task bar → calculate new dates → validate no conflicts → call `onTaskDateChanged`
2. Provider updates task → notify listeners → Gantt rebuilds
3. Resize keeps duration constant (moves start/end together)

### Conflict Validation (MVP Scope)

For MVP, conflict validation is minimal:
- **Hard constraint**: End date must be after start date
- **Dependencies**: If a task has predecessors, its start date cannot be before the predecessor's end date
- **Out of scope for MVP**: Resource overlap validation, working hours, weekends/holidays
- **Post-MVP considerations**: Resource capacity conflicts, critical path analysis

### Rendering

- Task bars colored by status
- Progress bar overlay for percentComplete
- Resource name if assigned
- Dependency arrows drawn with bezier curves

## File Import

MS Project XML import workflow:

```dart
class MsProjectXmlParser {
  Future<Project> parseXml(String xmlContent);
}
```

### Import Flow

1. User clicks "Import Project" button
2. File picker opens (`.xml` filter only)
3. User selects file
4. Parser reads XML and maps to `Project` model
5. Preview dialog shows imported project summary
6. User confirms → Save to Hive → Set as active project

### XML Mapping

```xml
<Project>
  <Name>Project Name</Name>
  <StartDate>2024-01-01</StartDate>
  <Tasks>
    <Task>
      <UID>1</UID>
      <Name>Task Name</Name>
      <Start>2024-01-01</Start>
      <Finish>2024-01-05</Finish>
      <Duration>4d</Duration>
      <PredecessorLink>
        <PredecessorUID>0</PredecessorUID>
      </PredecessorLink>
    </Task>
  </Tasks>
</Project>
```

### Error Handling

- Invalid XML structure
- Missing required fields
- Date parsing errors

## Storage

Persistence using Hive for local-only storage:

```dart
class HiveService {
  static const String _projectsBoxName = 'projects';
  static const String _settingsBoxName = 'settings';

  Future<void> init() async {
    await Hive.initFlutter();
    // Register adapters...
    await Hive.openBox(_projectsBoxName);
    await Hive.openBox(_settingsBoxName);
  }

  Box<Project> get projectsBox => Hive.box(_projectsBoxName);
}
```

### Storage Strategy

- Each `Project` stored as separate key-value entry keyed by project ID
- Project IDs are maintained in a separate list in the settings box for efficient listing: `settingsBox.put('project_ids', [id1, id2, ...])`
- Provider loads this list on startup to populate `_allProjects`
- Settings box stores app preferences
- All operations wrapped in `Future` for consistency

## UI Structure

### App Shell

- Left sidebar: Navigation (Projects, Import, Settings)
- Main content area: Dynamic based on selection

### Screens

1. **Projects List Screen** - Grid/list of all saved projects, create/delete
2. **Project Detail Screen** - Split view: task list left, Gantt chart right
3. **Task Edit Dialog** - Edit task details, add/remove dependencies
4. **Import Screen** - File picker with drag & drop zone
5. **Settings Screen** - Theme toggle, default view settings (placeholder for MVP)

## Testing Strategy

### Unit Tests

- Model validation and computed properties
- XML parser with sample MS Project XML files
- Hive adapter serialization
- Date range calculations
- Dependency cycle detection

### Widget Tests

- Gantt chart task positioning
- Task list rendering
- Import dialog behavior
- Task edit dialog form validation

### Integration Tests

- Full import flow: select → parse → save → verify
- Create project → add task → assign resource → verify persistence
- Drag task in Gantt → verify data model updates

### Key Test Scenarios

- Opening/closing projects preserves state
- Task dependency validation (no circular dependencies)
- Date conflict detection (end before start)
- Import error handling (malformed XML)

## Dependencies

- `flutter: sdk`
- `provider: ^6.1.2` - State management
- `file_picker: ^8.1.6` - File selection
- `path_provider: ^2.1.5` - File paths
- `xml: ^6.5.0` - XML parsing
- `hive: ^2.2.3` - Local storage
- `hive_flutter: ^1.1.0` - Flutter Hive support
- `uuid: ^4.5.1` - UUID generation
- `hive_generator: ^2.0.1` - Code generation
- `build_runner: ^2.4.13` - Code generation

## Future Scope (Post-MVP)

- **Microsoft Project binary (.mpp) format support** - Will likely require `mpxj` library via platform channels (requires native integration) since pure Dart .mpp parsers don't exist
- Team collaboration features
- AI agent integration via MCP
- Resource allocation optimization
- Export to MS Project format
- Advanced Gantt features (zoom levels, critical path)
- Reports and analytics
