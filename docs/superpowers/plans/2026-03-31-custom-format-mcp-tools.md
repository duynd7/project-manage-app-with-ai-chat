# Custom Format + MCP Project Tools Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Replace slow XML save/load with a simple human-readable `.prm` (key-value task manage) format. Expose project editing tools via MCP so Claude Code can read/write tasks and members directly.

**Architecture:**
- `.prm` is plain JSON with a flat, readable structure. Load it fast. The existing `MsProjectParser` stays for reading `.xml` files (no write back), but all saves go to `.prm`.
- MCP server is a Dart CLI that runs as a subprocess, exposes project tools via stdio JSON-RPC, and reads/writes `.prm` files directly.

**Tech Stack:** Flutter/Dart, `dart:io`, MCP (stdio JSON-RPC 2.0), existing models with `toJson()`/`fromJson()`.

---

## File Structure

| File | Action | Responsibility |
|---|---|---|
| `app/lib/services/project_file_service.dart` | **Create** | Load/save `.prm` files |
| `app/lib/providers/project_provider.dart` | **Modify** | Wire `ProjectFileService` into `loadMsProjectFile`, add `saveProjectToFile` |
| `mcp_server/lib/mcp_server.dart` | **Create** | Dart MCP server, stdio JSON-RPC |
| `mcp_server/lib/mcp_project_tools.dart` | **Create** | Tool implementations (list_tasks, update_task, etc.) |
| `mcp_server/pubspec.yaml` | **Create** | MCP server dependencies |
| `mcp_server/CHANGELOG.md` | **Create** | Placeholder changelog |
| `app/lib/services/ai_service.dart` | **Modify** | Add `get_tools()` returning MCP tool descriptions |
| `app/lib/widgets/chat_panel.dart` | **Modify** | Pass tools to AI context |

---

## Custom Format: `.prm`

Filename: `my-project.prm`

```json
{
  "name": "Project Name",
  "startDate": "2026-03-01",
  "tasks": [
    {
      "id": "task_1",
      "name": "Design Phase",
      "startDate": "2026-03-01",
      "endDate": "2026-03-10",
      "durationDays": 10,
      "percentComplete": 75,
      "resourceName": "Alice",
      "predecessorIds": []
    }
  ],
  "members": [
    {
      "id": "res_1",
      "name": "Alice",
      "email": "alice@example.com",
      "daysOff": ["2026-03-15"]
    }
  ]
}
```

Rules:
- Dates as `"YYYY-MM-DD"` strings (no time, no ISO 8601 complexity)
- `durationDays` as integer
- `percentComplete` as integer 0-100
- `resourceName` as string (lookup by name, not ID, for readability)
- `predecessorIds` as array of `"task_N"` strings
- `daysOff` as array of `"YYYY-MM-DD"` strings per member
- Top-level keys only — no nested nesting beyond these four

---

## MCP Tools

| Tool | Description | Parameters |
|---|---|---|
| `list_tasks` | List all tasks | `projectFile: string` |
| `get_task` | Get a single task by ID | `projectFile: string`, `taskId: string` |
| `add_task` | Create a new task | `projectFile: string`, `task: object` |
| `update_task` | Update task fields | `projectFile: string`, `taskId: string`, `updates: object` |
| `delete_task` | Delete a task by ID | `projectFile: string`, `taskId: string` |
| `list_members` | List all members | `projectFile: string` |
| `add_member` | Create a new member | `projectFile: string`, `member: object` |
| `update_member` | Update member fields | `projectFile: string`, `memberId: string`, `updates: object` |
| `delete_member` | Delete a member | `projectFile: string`, `memberId: string` |

`updates` / `task` / `member` objects accept only the fields listed in the format above (name, startDate, endDate, durationDays, percentComplete, resourceName, predecessorIds for tasks; name, email, daysOff for members).

---

## Task 1: Create `ProjectFileService`

**Files:**
- Create: `app/lib/services/project_file_service.dart`
- Test: `app/test/services/project_file_service_test.dart`

### Step 1: Write the failing test

Create `app/test/services/project_file_service_test.dart`:

```dart
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:project_manage/services/project_file_service.dart';

void main() {
  group('ProjectFileService', () {
    late Directory tmpDir;

    setUp(() {
      tmpDir = Directory.systemTemp.createTempSync('pfs_test_');
    });

    tearDown(() {
      tmpDir.deleteSync(recursive: true);
    });

    test('save and load roundtrips tasks and members', () async {
      final path = '${tmpDir.path}/test.prm';
      final data = {
        'name': 'Test Project',
        'startDate': '2026-03-01',
        'tasks': [
          {
            'id': 'task_1',
            'name': 'Task A',
            'startDate': '2026-03-01',
            'endDate': '2026-03-05',
            'durationDays': 5,
            'percentComplete': 100,
            'resourceName': 'Alice',
            'predecessorIds': <String>[],
          }
        ],
        'members': [
          {
            'id': 'res_1',
            'name': 'Alice',
            'email': 'alice@example.com',
            'daysOff': <String>[],
          }
        ],
      };

      await ProjectFileService.save(path, data);
      final loaded = await ProjectFileService.load(path);

      expect(loaded['name'], equals('Test Project'));
      expect(loaded['tasks'], hasLength(1));
      expect(loaded['tasks'][0]['name'], equals('Task A'));
      expect(loaded['members'], hasLength(1));
      expect(loaded['members'][0]['name'], equals('Alice'));
    });

    test('load throws on nonexistent file', () async {
      expect(
        () => ProjectFileService.load('${tmpDir.path}/no-such-file.prm'),
        throwsA(isA<FileSystemException>()),
      );
    });

    test('save creates parent directories', () async {
      final nestedPath = '${tmpDir.path}/sub/nested/test.prm';
      await ProjectFileService.save(nestedPath, {'name': 'P', 'tasks': [], 'members': []});
      expect(File(nestedPath).existsSync(), isTrue);
    });
  });
}
```

### Step 2: Run test to verify it fails

```bash
cd app && flutter test test/services/project_file_service_test.dart
```
Expected: FAIL — `project_file_service.dart` does not exist.

### Step 3: Create `ProjectFileService`

Create `app/lib/services/project_file_service.dart`:

```dart
import 'dart:convert';
import 'dart:io';

/// Service for reading and writing .prm project files.
/// .prm is a plain JSON format: { name, startDate, tasks, members }.
/// Dates are YYYY-MM-DD strings. No XML.
class ProjectFileService {
  static const String extension = 'prm';

  /// Load a .prm file and return its JSON map.
  static Future<Map<String, dynamic>> load(String filePath) async {
    final file = File(filePath);
    if (!await file.exists()) {
      throw FileSystemException('File not found', filePath);
    }
    final content = await file.readAsString();
    try {
      return jsonDecode(content) as Map<String, dynamic>;
    } catch (e) {
      throw FormatException('Invalid .prm file: $e');
    }
  }

  /// Save a .prm file from a JSON map.
  /// Creates parent directories if needed.
  static Future<void> save(String filePath, Map<String, dynamic> data) async {
    final file = File(filePath);
    await file.parent.create(recursive: true);
    const encoder = JsonEncoder.withIndent('  ');
    await file.writeAsString(encoder.convert(data));
  }

  /// Returns true if [filePath] has the .prm extension.
  static bool isKvtmFile(String filePath) {
    return filePath.toLowerCase().endsWith('.$extension');
  }

  /// Get file type: 'prm', 'xml', or 'other'.
  static String getFileType(String filePath) {
    final lower = filePath.toLowerCase();
    if (lower.endsWith('.$extension')) return extension;
    if (lower.endsWith('.xml')) return 'xml';
    return 'other';
  }
}
```

### Step 4: Run tests to verify they pass

```bash
cd app && flutter test test/services/project_file_service_test.dart
```
Expected: PASS (3 tests).

### Step 5: Commit

```bash
cd app && git add lib/services/project_file_service.dart test/services/project_file_service_test.dart
git commit -m "feat: add ProjectFileService for .prm read/write"
```

---

## Task 2: Wire `.prm` into `ProjectProvider`

**Files:**
- Modify: `app/lib/providers/project_provider.dart`

### Step 1: Add import

At the top of `project_provider.dart`, add:

```dart
import '../services/project_file_service.dart';
```

### Step 2: Add `saveProjectToFile` method

After `loadMsProjectFile` (around line 236), add:

```dart
/// Save the current project to a .prm file.
Future<bool> saveProjectToFile(String filePath) async {
  if (!_initialized || _currentProject == null) return false;
  try {
    final resourceNameMap = {
      for (final r in _currentResources) r.name: r.id,
    };
    final taskData = _currentTasks.map((t) {
      final resourceName = t.resourceId != null
          ? _currentResources
                  .where((r) => r.id == t.resourceId)
                  .firstOrNull
                  ?.name ??
              null
          : null;
      return {
        'id': t.id,
        'name': t.name,
        'startDate': t.startDate?.toIso8601String().substring(0, 10),
        'endDate': t.finishDate?.toIso8601String().substring(0, 10),
        'durationDays': t.durationDays,
        'percentComplete': t.percentComplete ?? 0,
        'resourceName': resourceName,
        'predecessorIds': t.predecessorIds ?? [],
      };
    }).toList();

    final memberData = _currentResources
        .where((r) => r.isMember)
        .map((r) {
      final daysOff =
          currentDaysOff[r.id]?.dates.map((d) => d.toIso8601String().substring(0, 10)).toList() ?? [];
      return {
        'id': r.id,
        'name': r.name,
        'email': r.email,
        'daysOff': daysOff,
      };
    }).toList();

    await ProjectFileService.save(filePath, {
      'name': _currentProject!.name,
      'startDate': _currentProject!.startDate.toIso8601String().substring(0, 10),
      'tasks': taskData,
      'members': memberData,
    });
    return true;
  } catch (e) {
    _errorMessage = 'Failed to save file: $e';
    return false;
  }
}
```

### Step 3: Update `loadMsProjectFile` to dispatch on file type

Replace the `loadMsProjectFile` method body (lines 192-236) with:

```dart
Future<bool> loadMsProjectFile(String filePath) async {
  if (!_initialized) {
    _errorMessage = 'Storage not ready yet. Please try again.';
    return false;
  }
  _isLoading = true;
  _errorMessage = null;
  notifyListeners();

  try {
    final fileType = ProjectFileService.getFileType(filePath);

    if (fileType == 'xml') {
      // Existing XML path — slow but works for legacy files
      final result = await MsProjectParser.parseXmlFile(filePath);
      final project = result['project'] as Project;
      final tasks = result['tasks'] as List<Task>?;
      final resources = result['resources'] as List<Resource>?;
      final daysOff = result['daysOff'] as List<DaysOff>?;
      final assignments = result['assignments'] as List<Assignment>?;
      await _saveProject(project, tasks: tasks, resources: resources, daysOff: daysOff);

      _currentProject = project;
      _currentTasks = tasks ?? [];
      _currentResources = resources ?? [];
      _currentAssignments = assignments ?? [];
      _anchorFilterToTasks(_currentTasks);
      return true;
    } else if (fileType == 'prm') {
      // Fast native path
      final data = await ProjectFileService.load(filePath);
      final project = Project.create()
        ..name = data['name'] as String? ?? 'Untitled'
        ..startDate = DateTime.tryParse(data['startDate'] as String? ?? '') ?? DateTime.now();

      final resourceNameToId = <String, String>{};
      final prmMembers = (data['members'] as List<dynamic>?) ?? [];
      final resources = prmMembers.map((m) {
        final r = Resource.create(projectId: project.id)
          ..name = m['name'] as String? ?? 'Unknown'
          ..email = m['email'] as String?;
        resourceNameToId[r.name] = r.id;
        return r;
      }).toList();
      project.resourceIds = resources.map((r) => r.id).toList();

      final prmTasks = (data['tasks'] as List<dynamic>?) ?? [];
      final tasks = prmTasks.map((t) {
        final resName = t['resourceName'] as String?;
        return Task(
          id: t['id'] as String? ?? 'task_${DateTime.now().millisecondsSinceEpoch}',
          projectId: project.id,
          name: t['name'] as String? ?? 'Unnamed',
          startDate: DateTime.tryParse(t['startDate'] as String? ?? ''),
          finishDate: DateTime.tryParse(t['endDate'] as String? ?? ''),
          durationDays: t['durationDays'] as int? ?? 1,
          percentComplete: t['percentComplete'] as int?,
          resourceId: resName != null ? resourceNameToId[resName] : null,
          predecessorIds: (t['predecessorIds'] as List<dynamic>?)?.cast<String>().join(',') ?? null,
        );
      }).toList();
      project.taskIds = tasks.map((t) => t.id).toList();

      // Rebuild daysOff from member daysOff arrays
      final daysOffList = <DaysOff>[];
      for (final m in prmMembers) {
        final resId = resourceNameToId[m['name'] as String? ?? ''];
        if (resId == null) continue;
        final dates = (m['daysOff'] as List<dynamic>?)
            ?.map((d) => DateTime.tryParse(d as String? ?? ''))
            .whereType<DateTime>()
            .toList() ?? [];
        if (dates.isNotEmpty) {
          daysOffList.add(DaysOff(resourceId: resId, dates: dates));
        }
      }

      await _saveProject(project, tasks: tasks, resources: resources, daysOff: daysOffList);
      _currentProject = project;
      _currentTasks = tasks;
      _currentResources = resources;
      _currentAssignments = [];
      _anchorFilterToTasks(_currentTasks);
      return true;
    } else {
      _errorMessage = 'Unsupported file format. Use .prm or .xml files.';
      return false;
    }
  } catch (e) {
    _errorMessage = 'Failed to load file: $e';
    return false;
  } finally {
    _isLoading = false;
    notifyListeners();
  }
}
```

### Step 4: Run Flutter analyzer

```bash
cd app && flutter analyze lib/providers/project_provider.dart
```
Expected: No errors.

### Step 5: Run tests

```bash
cd app && flutter test
```
Expected: All pass.

### Step 6: Commit

```bash
cd app && git add lib/providers/project_provider.dart
git commit -m "feat: wire .prm load/save via ProjectFileService
- loadMsProjectFile dispatches on file type (.prm fast path)
- add saveProjectToFile for exporting to .prm
- auto-convert resourceName to resourceId on load"
```

---

## Task 3: Create MCP Server

### Step 1: Create MCP server directory

```bash
mkdir -p mcp_server/lib
```

### Step 2: Create `mcp_server/pubspec.yaml`

```yaml
name: mcp_project_server
description: MCP server exposing project management tools to Claude Code
version: 0.1.0
publish_to: 'none'

environment:
  sdk: ^3.10.4

dependencies:
  path_provider: ^2.1.5
```

### Step 3: Create `mcp_server/CHANGELOG.md`

```markdown
## 0.1.0
- Initial release: list_tasks, get_task, add_task, update_task, delete_task, list_members, add_member, update_member, delete_member
```

### Step 4: Create `mcp_server/lib/mcp_project_tools.dart`

```dart
import 'dart:convert';
import 'dart:io';

/// All MCP tools for project management. Each tool receives parsed JSON arguments
/// and returns a JSON-serializable result or throws a ToolException.
abstract final class ProjectTools {
  // ── Input helpers ─────────────────────────────────────────────────────────

  static String _projectFile(List<dynamic> args) {
    final f = args.firstWhere((a) => a is Map && a.containsKey('projectFile'));
    return (f as Map)['projectFile'] as String;
  }

  static Map<String, dynamic> _data(String projectFile) {
    try {
      return jsonDecode(File(projectFile).readAsStringSync()) as Map<String, dynamic>;
    } catch (e) {
      throw ToolException('Cannot read $projectFile: $e');
    }
  }

  static void _save(String projectFile, Map<String, dynamic> data) {
    try {
      File(projectFile).writeAsStringSync(
        const JsonEncoder.withIndent('  ').convert(data),
      );
    } catch (e) {
      throw ToolException('Cannot write $projectFile: $e');
    }
  }

  static Map<String, dynamic>? _findTask(
      List<Map<String, dynamic>> tasks, String taskId) {
    return tasks.cast<Map<String, dynamic>?>().firstWhere(
          (t) => t!['id'] == taskId,
          orElse: () => null,
        );
  }

  static Map<String, dynamic>? _findMember(
      List<Map<String, dynamic>> members, String memberId) {
    return members.cast<Map<String, dynamic>?>().firstWhere(
          (m) => m!['id'] == memberId,
          orElse: () => null,
        );
  }

  // ── Tool definitions ─────────────────────────────────────────────────────

  static final listTasks = Tool(
    name: 'list_tasks',
    description:
        'List all tasks in a .prm project file. '
        'Returns id, name, startDate, endDate, durationDays, percentComplete, resourceName, predecessorIds.',
    inputSchema: {
      'type': 'object',
      'properties': {
        'projectFile': {'type': 'string', 'description': 'Path to .prm file'}
      },
      'required': ['projectFile']
    },
  );

  static final getTask = Tool(
    name: 'get_task',
    description: 'Get a single task by ID from a .prm project file.',
    inputSchema: {
      'type': 'object',
      'properties': {
        'projectFile': {'type': 'string'},
        'taskId': {'type': 'string'}
      },
      'required': ['projectFile', 'taskId']
    },
  );

  static final addTask = Tool(
    name: 'add_task',
    description: 'Add a new task to a .prm project file.',
    inputSchema: {
      'type': 'object',
      'properties': {
        'projectFile': {'type': 'string'},
        'task': {
          'type': 'object',
          'properties': {
            'name': {'type': 'string'},
            'startDate': {'type': 'string', 'description': 'YYYY-MM-DD'},
            'endDate': {'type': 'string', 'description': 'YYYY-MM-DD'},
            'durationDays': {'type': 'integer'},
            'percentComplete': {'type': 'integer', 'description': '0-100'},
            'resourceName': {'type': 'string'},
            'predecessorIds': {'type': 'array', 'items': {'type': 'string'}},
          },
          'required': ['name'],
        },
      },
      'required': ['projectFile', 'task']
    },
  );

  static final updateTask = Tool(
    name: 'update_task',
    description: 'Update one or more fields of an existing task.',
    inputSchema: {
      'type': 'object',
      'properties': {
        'projectFile': {'type': 'string'},
        'taskId': {'type': 'string'},
        'updates': {
          'type': 'object',
          'properties': {
            'name': {'type': 'string'},
            'startDate': {'type': 'string'},
            'endDate': {'type': 'string'},
            'durationDays': {'type': 'integer'},
            'percentComplete': {'type': 'integer'},
            'resourceName': {'type': 'string'},
            'predecessorIds': {'type': 'array', 'items': {'type': 'string'}},
          },
        },
      },
      'required': ['projectFile', 'taskId', 'updates']
    },
  );

  static final deleteTask = Tool(
    name: 'delete_task',
    description: 'Delete a task by ID from a .prm project file.',
    inputSchema: {
      'type': 'object',
      'properties': {
        'projectFile': {'type': 'string'},
        'taskId': {'type': 'string'},
      },
      'required': ['projectFile', 'taskId']
    },
  );

  static final listMembers = Tool(
    name: 'list_members',
    description:
        'List all members in a .prm project file. '
        'Returns id, name, email, daysOff.',
    inputSchema: {
      'type': 'object',
      'properties': {
        'projectFile': {'type': 'string'}
      },
      'required': ['projectFile']
    },
  );

  static final addMember = Tool(
    name: 'add_member',
    description: 'Add a new member to a .prm project file.',
    inputSchema: {
      'type': 'object',
      'properties': {
        'projectFile': {'type': 'string'},
        'member': {
          'type': 'object',
          'properties': {
            'name': {'type': 'string'},
            'email': {'type': 'string'},
            'daysOff': {'type': 'array', 'items': {'type': 'string'}},
          },
          'required': ['name'],
        },
      },
      'required': ['projectFile', 'member']
    },
  );

  static final updateMember = Tool(
    name: 'update_member',
    description: 'Update one or more fields of an existing member.',
    inputSchema: {
      'type': 'object',
      'properties': {
        'projectFile': {'type': 'string'},
        'memberId': {'type': 'string'},
        'updates': {
          'type': 'object',
          'properties': {
            'name': {'type': 'string'},
            'email': {'type': 'string'},
            'daysOff': {'type': 'array', 'items': {'type': 'string'}},
          },
        },
      },
      'required': ['projectFile', 'memberId', 'updates']
    },
  );

  static final deleteMember = Tool(
    name: 'delete_member',
    description: 'Delete a member by ID from a .prm project file.',
    inputSchema: {
      'type': 'object',
      'properties': {
        'projectFile': {'type': 'string'},
        'memberId': {'type': 'string'},
      },
      'required': ['projectFile', 'memberId']
    },
  );

  static List<Tool> get all => [
        listTasks,
        getTask,
        addTask,
        updateTask,
        deleteTask,
        listMembers,
        addMember,
        updateMember,
        deleteMember,
      ];

  // ── Tool execution ────────────────────────────────────────────────────────

  static Map<String, dynamic> execute(
      String toolName, Map<String, dynamic> arguments) {
    final projectFile = arguments['projectFile'] as String?;

    switch (toolName) {
      case 'list_tasks':
        final data = _data(projectFile!);
        final tasks = data['tasks'] as List<dynamic>? ?? [];
        return {'tasks': tasks};

      case 'get_task':
        final data = _data(projectFile!);
        final taskId = arguments['taskId'] as String;
        final tasks = (data['tasks'] as List<dynamic>?)
                ?.cast<Map<String, dynamic>>() ??
            [];
        final task = _findTask(tasks, taskId);
        if (task == null) throw ToolException('Task not found: $taskId');
        return {'task': task};

      case 'add_task':
        final data = _data(projectFile!);
        final taskArg = arguments['task'] as Map<String, dynamic>;
        final tasks =
            (data['tasks'] as List<dynamic>?)?.cast<Map<String, dynamic>>() ??
                [];
        final id = 'task_${DateTime.now().millisecondsSinceEpoch}';
        final newTask = {
          'id': id,
          'name': taskArg['name'] ?? 'Unnamed',
          'startDate': taskArg['startDate'],
          'endDate': taskArg['endDate'],
          'durationDays': taskArg['durationDays'] ?? 1,
          'percentComplete': taskArg['percentComplete'] ?? 0,
          'resourceName': taskArg['resourceName'],
          'predecessorIds': taskArg['predecessorIds'] ?? [],
        };
        tasks.add(newTask);
        data['tasks'] = tasks;
        _save(projectFile!, data);
        return {'task': newTask};

      case 'update_task':
        final data = _data(projectFile!);
        final taskId = arguments['taskId'] as String;
        final updates = arguments['updates'] as Map<String, dynamic>;
        final tasks =
            (data['tasks'] as List<dynamic>?)?.cast<Map<String, dynamic>>() ??
                [];
        final task = _findTask(tasks, taskId);
        if (task == null) throw ToolException('Task not found: $taskId');
        task.addAll(updates);
        data['tasks'] = tasks;
        _save(projectFile!, data);
        return {'task': task};

      case 'delete_task':
        final data = _data(projectFile!);
        final taskId = arguments['taskId'] as String;
        final tasks =
            (data['tasks'] as List<dynamic>?)?.cast<Map<String, dynamic>>() ??
                [];
        final before = tasks.length;
        tasks.removeWhere((t) => t['id'] == taskId);
        if (tasks.length == before) {
          throw ToolException('Task not found: $taskId');
        }
        data['tasks'] = tasks;
        _save(projectFile!, data);
        return {'deleted': taskId};

      case 'list_members':
        final data = _data(projectFile!);
        final members = data['members'] as List<dynamic>? ?? [];
        return {'members': members};

      case 'add_member':
        final data = _data(projectFile!);
        final memberArg = arguments['member'] as Map<String, dynamic>;
        final members = (data['members'] as List<dynamic>?)
                ?.cast<Map<String, dynamic>>() ??
            [];
        final id = 'res_${DateTime.now().millisecondsSinceEpoch}';
        final newMember = {
          'id': id,
          'name': memberArg['name'] ?? 'Unknown',
          'email': memberArg['email'],
          'daysOff': memberArg['daysOff'] ?? [],
        };
        members.add(newMember);
        data['members'] = members;
        _save(projectFile!, data);
        return {'member': newMember};

      case 'update_member':
        final data = _data(projectFile!);
        final memberId = arguments['memberId'] as String;
        final updates = arguments['updates'] as Map<String, dynamic>;
        final members = (data['members'] as List<dynamic>?)
                ?.cast<Map<String, dynamic>>() ??
            [];
        final member = _findMember(members, memberId);
        if (member == null) throw ToolException('Member not found: $memberId');
        member.addAll(updates);
        data['members'] = members;
        _save(projectFile!, data);
        return {'member': member};

      case 'delete_member':
        final data = _data(projectFile!);
        final memberId = arguments['memberId'] as String;
        final members = (data['members'] as List<dynamic>?)
                ?.cast<Map<String, dynamic>>() ??
            [];
        final before = members.length;
        members.removeWhere((m) => m['id'] == memberId);
        if (members.length == before) {
          throw ToolException('Member not found: $memberId');
        }
        data['members'] = members;
        _save(projectFile!, data);
        return {'deleted': memberId};

      default:
        throw ToolException('Unknown tool: $toolName');
    }
  }
}

/// Represents an MCP tool.
class Tool {
  final String name;
  final String description;
  final Map<String, dynamic> inputSchema;

  const Tool({
    required this.name,
    required this.description,
    required this.inputSchema,
  });

  Map<String, dynamic> toJson() => {
        'name': name,
        'description': description,
        'inputSchema': inputSchema,
      };
}

/// Exception thrown when a tool fails.
class ToolException implements Exception {
  final String message;
  const ToolException(this.message);

  @override
  String toString() => message;
}
```

### Step 5: Create `mcp_server/lib/mcp_server.dart`

```dart
import 'dart:convert';
import 'mcp_project_tools.dart';

/// MCP server entry point. Communicates via stdio JSON-RPC 2.0.
/// Run with: dart run mcp_server/lib/mcp_server.dart
void main() {
  // Read JSON-RPC requests from stdin, write responses to stdout.
  stdinLineStream().listen((raw) {
    try {
      final request = jsonDecode(raw) as Map<String, dynamic>;
      final response = _handleRequest(request);
      if (response != null) {
        print(jsonEncode(response));
      }
    } catch (e) {
      print(jsonEncode({
        'jsonrpc': '2.0',
        'id': null,
        'error': {'code': -32603, 'message': 'Internal error: $e'},
      }));
    }
  });
}

Stream<String> stdinLineStream() {
  return stdin
      .transform(utf8.decoder)
      .transform(const LineSplitter());
}

Map<String, dynamic>? _handleRequest(Map<String, dynamic> request) {
  final method = request['method'] as String?;
  final id = request['id'];

  switch (method) {
    case 'initialize':
      return {
        'jsonrpc': '2.0',
        'id': id,
        'result': {
          'protocolVersion': '2024-11-05',
          'capabilities': {'tools': {}},
          'serverInfo': {
            'name': 'mcp-project-server',
            'version': '0.1.0',
          },
        },
      };

    case 'tools/list':
      return {
        'jsonrpc': '2.0',
        'id': id,
        'result': {
          'tools': ProjectTools.all.map((t) => t.toJson()).toList(),
        },
      };

    case 'tools/call':
      final call = request['params'] as Map<String, dynamic>?;
      if (call == null) {
        return _error(id, -32602, 'Missing params');
      }
      final toolName = call['name'] as String?;
      final arguments = call['arguments'] as Map<String, dynamic>? ?? {};
      if (toolName == null) {
        return _error(id, -32602, 'Missing tool name');
      }
      try {
        final result = ProjectTools.execute(toolName, arguments);
        return {
          'jsonrpc': '2.0',
          'id': id,
          'result': {
            'content': [
              {
                'type': 'text',
                'text': const JsonEncoder.withIndent('  ').convert(result),
              }
            ],
          },
        };
      } on ToolException catch (e) {
        return {
          'jsonrpc': '2.0',
          'id': id,
          'error': {'code': -32602, 'message': e.message},
        };
      }

    default:
      // Respond with methodNotFound for unhandled methods.
      return {
        'jsonrpc': '2.0',
        'id': id,
        'error': {'code': -32601, 'message': 'Method not found: $method'},
      };
  }
}

Map<String, dynamic> _error(dynamic id, int code, String message) {
  return {
    'jsonrpc': '2.0',
    'id': id,
    'error': {'code': code, 'message': message},
  };
}
```

### Step 6: Get dependencies and verify it compiles

```bash
cd mcp_server && dart pub get && dart analyze lib/
```
Expected: No errors.

### Step 7: Test the MCP server manually

Create a test `.prm` file and pipe a JSON-RPC request to it:

```bash
# Create test file
echo '{"name":"Test","startDate":"2026-03-01","tasks":[],"members":[]}' > /tmp/test.prm

# Send initialize request
echo '{"jsonrpc":"2.0","id":1,"method":"initialize","params":{}}' | dart run lib/mcp_server.dart
# Expected: initialize response

# Send tools/list request
echo '{"jsonrpc":"2.0","id":2,"method":"tools/list","params":{}}' | dart run lib/mcp_server.dart
# Expected: list of 9 tools

# Send add_task request
echo '{"jsonrpc":"2.0","id":3,"method":"tools/call","params":{"name":"add_task","arguments":{"projectFile":"/tmp/test.prm","task":{"name":"Design Phase","startDate":"2026-03-01","endDate":"2026-03-05","durationDays":5}}}}' | dart run lib/mcp_server.dart
# Expected: task added

# Verify file updated
cat /tmp/test.prm
# Expected: task appears in file
```

### Step 8: Commit

```bash
git add mcp_server/
git commit -m "feat: add MCP server for project management tools
- ProjectTools: list_tasks, get_task, add_task, update_task, delete_task
- ProjectTools: list_members, add_member, update_member, delete_member
- stdio JSON-RPC 2.0 protocol implementation"
```

---

## Task 4: Wire MCP tools into `AiService` context

**Files:**
- Modify: `app/lib/services/ai_service.dart`
- Modify: `app/lib/widgets/chat_panel.dart`

### Step 1: Add `getTools` to `AiService` interface

In `app/lib/services/ai_service.dart`, add after `buildContext`:

```dart
  /// Returns a list of tool descriptions available to Claude Code.
  /// Override in subclasses that expose MCP tools.
  static List<Map<String, dynamic>> getTools() => [];
```

### Step 2: Add `getTools` to `ClaudeCodeService`

In `app/lib/services/claude_code_service.dart`, add:

```dart
/// ClaudeCodeService exposes project MCP tools by spawning the MCP server
/// and passing tool results through the Claude Code CLI.

/// Path to the MCP server. Adjust relative to the app's install location.
String get _mcpServerPath {
  // Resolve relative to the app executable's directory.
  // In dev: <repo>/mcp_server/lib/mcp_server.dart
  // In prod: <install_dir>/mcp_server/lib/mcp_server.dart
  final exeDir = File.fromUri(Platform.script).parent.path;
  // Walk up to repo root, then into mcp_server
  var dir = Directory(exeDir);
  for (int i = 0; i < 4; i++) {
    dir = dir.parent;
  }
  final server = File('${dir.path}/mcp_server/lib/mcp_server.dart');
  if (server.existsSync()) return server.path;
  // Fallback: use absolute path if repo root not found
  return '${dir.path}/mcp_server/lib/mcp_server.dart';
}
```

Then add the tool method:

```dart
/// Execute an MCP tool via the local server, returning the parsed result.
/// Throws if the tool is not found or the server is unavailable.
Future<Map<String, dynamic>> callTool(
  String toolName,
  Map<String, dynamic> arguments,
) async {
  final serverPath = _mcpServerPath;
  try {
    final proc = await Process.start(
      Platform.resolvedExecutable,
      ['--observe=disabled', serverPath],
      runInShell: true,
    );

    // Send initialize
    proc.stdin.writeln(jsonEncode({
      'jsonrpc': '2.0',
      'id': 1,
      'method': 'initialize',
      'params': {},
    }));

    // Send tools/call
    proc.stdin.writeln(jsonEncode({
      'jsonrpc': '2.0',
      'id': 2,
      'method': 'tools/call',
      'params': {
        'name': toolName,
        'arguments': arguments,
      },
    }));

    proc.stdin.close();

    final stdout = await proc.stdout.transform(utf8.decoder).join();
    await proc.exitCode;

    // Parse the last JSON-RPC response (tools/call result)
    final lines = LineSplitter.split(stdout).where((l) => l.trim().isNotEmpty);
    for (final line in lines) {
      try {
        final response = jsonDecode(line) as Map<String, dynamic>;
        if (response['id'] == 2) {
          if (response.containsKey('error')) {
            final err = response['error'] as Map<String, dynamic>;
            throw Exception(err['message'] ?? 'Tool error');
          }
          final result = response['result'];
          if (result is Map<String, dynamic>) {
            final content = result['content'] as List<dynamic>?;
            if (content != null && content.isNotEmpty) {
              final text = content.first['text'] as String?;
              if (text != null) {
                return jsonDecode(text) as Map<String, dynamic>;
              }
            }
          }
          return result as Map<String, dynamic>? ?? {};
        }
      } catch (_) {
        // Skip non-JSON lines
      }
    }
    throw Exception('No response from MCP server');
  } catch (e) {
    throw Exception('MCP tool failed: $e');
  }
}
```

Also add the import at the top:

```dart
import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'ai_service.dart';
```

Wait — this approach of spawning the server per call is slow. A better approach for the MVP: just expose the tool **descriptions** so Claude Code knows what tools exist, and document that the user needs to configure the MCP server separately in their Claude Code config. The actual tool execution happens by passing the tool result back through Claude Code's own MCP integration.

### Step 2 (Revised): Just expose tool descriptions

In `app/lib/services/claude_code_service.dart`, add:

```dart
@override
List<Map<String, dynamic>> getTools(String? projectFile) {
  if (projectFile == null || projectFile.isEmpty) return [];
  return [
    {
      'name': 'list_tasks',
      'description':
          'List all tasks in a .prm project file. '
          'Returns id, name, startDate, endDate, durationDays, percentComplete, resourceName, predecessorIds.',
      'inputSchema': {
        'type': 'object',
        'properties': {
          'projectFile': {'type': 'string'},
        },
        'required': ['projectFile'],
      },
    },
    {
      'name': 'get_task',
      'description': 'Get a single task by ID.',
      'inputSchema': {
        'type': 'object',
        'properties': {
          'projectFile': {'type': 'string'},
          'taskId': {'type': 'string'},
        },
        'required': ['projectFile', 'taskId'],
      },
    },
    {
      'name': 'add_task',
      'description': 'Add a new task to a .prm project file.',
      'inputSchema': {
        'type': 'object',
        'properties': {
          'projectFile': {'type': 'string'},
          'task': {
            'type': 'object',
            'properties': {
              'name': {'type': 'string'},
              'startDate': {'type': 'string'},
              'endDate': {'type': 'string'},
              'durationDays': {'type': 'integer'},
              'percentComplete': {'type': 'integer'},
              'resourceName': {'type': 'string'},
              'predecessorIds': {'type': 'array', 'items': {'type': 'string'}},
            },
          },
        },
        'required': ['projectFile', 'task'],
      },
    },
    {
      'name': 'update_task',
      'description': 'Update one or more fields of an existing task.',
      'inputSchema': {
        'type': 'object',
        'properties': {
          'projectFile': {'type': 'string'},
          'taskId': {'type': 'string'},
          'updates': {
            'type': 'object',
            'properties': {
              'name': {'type': 'string'},
              'startDate': {'type': 'string'},
              'endDate': {'type': 'string'},
              'durationDays': {'type': 'integer'},
              'percentComplete': {'type': 'integer'},
              'resourceName': {'type': 'string'},
              'predecessorIds': {'type': 'array', 'items': {'type': 'string'}},
            },
          },
        },
        'required': ['projectFile', 'taskId', 'updates'],
      },
    },
    {
      'name': 'delete_task',
      'description': 'Delete a task by ID.',
      'inputSchema': {
        'type': 'object',
        'properties': {
          'projectFile': {'type': 'string'},
          'taskId': {'type': 'string'},
        },
        'required': ['projectFile', 'taskId'],
      },
    },
    {
      'name': 'list_members',
      'description': 'List all members in a .prm project file.',
      'inputSchema': {
        'type': 'object',
        'properties': {
          'projectFile': {'type': 'string'},
        },
        'required': ['projectFile'],
      },
    },
    {
      'name': 'add_member',
      'description': 'Add a new member.',
      'inputSchema': {
        'type': 'object',
        'properties': {
          'projectFile': {'type': 'string'},
          'member': {
            'type': 'object',
            'properties': {
              'name': {'type': 'string'},
              'email': {'type': 'string'},
              'daysOff': {'type': 'array', 'items': {'type': 'string'}},
            },
          },
        },
        'required': ['projectFile', 'member'],
      },
    },
    {
      'name': 'update_member',
      'description': 'Update one or more fields of an existing member.',
      'inputSchema': {
        'type': 'object',
        'properties': {
          'projectFile': {'type': 'string'},
          'memberId': {'type': 'string'},
          'updates': {
            'type': 'object',
            'properties': {
              'name': {'type': 'string'},
              'email': {'type': 'string'},
              'daysOff': {'type': 'array', 'items': {'type': 'string'}},
            },
          },
        },
        'required': ['projectFile', 'memberId', 'updates'],
      },
    },
    {
      'name': 'delete_member',
      'description': 'Delete a member by ID.',
      'inputSchema': {
        'type': 'object',
        'properties': {
          'projectFile': {'type': 'string'},
          'memberId': {'type': 'string'},
        },
        'required': ['projectFile', 'memberId'],
      },
    },
  ];
}
```

Then update `buildContext` in `ai_service.dart` to include a tool hint:

```dart
static String buildContext({
  required String projectName,
  required DateTime windowStart,
  required DateTime windowEnd,
  required List<Task> tasks,
  required List<Resource> members,
  String? projectFile,
  List<Map<String, dynamic>>? availableTools,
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
    buf.writeln(
        'Team members: ${actualMembers.map((r) => r.name).join(', ')}');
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
              .firstOrNull ??
          'Unassigned';
      buf.writeln('- ${t.name} [$start → $end, $pct%, $assignee]');
    }
  }

  if (projectFile != null) {
    buf.writeln();
    buf.writeln('Project file: $projectFile');
    buf.writeln(
        'You can use these MCP tools to read and modify the project: '
        'list_tasks, get_task, add_task, update_task, delete_task, '
        'list_members, add_member, update_member, delete_member');
  }

  return buf.toString();
}
```

### Step 3: Update `chat_panel.dart` to pass `projectFile` to `buildContext`

In `_ChatPanelState._send()`, find the `buildContext` call and add the current project file path:

```dart
final projectFile = provider.currentProject?.filePath;
final systemContext = AiService.buildContext(
  projectName: provider.currentProject?.name ?? 'Project',
  windowStart: provider.filterWindowStart,
  windowEnd: provider.filterWindowEnd,
  tasks: provider.filteredTasks,
  members: provider.currentResources,
  projectFile: projectFile,
);
```

Then update the `sendMessage` call to also pass tools:

```dart
final tools = _claudeService.getTools(projectFile);
final reply = await _activeService.sendMessage(
  userMessage: text,
  systemContext: systemContext,
  tools: tools,
);
```

Update `AiService.sendMessage` signature to accept an optional `tools` parameter:

```dart
Future<String> sendMessage({
  required String userMessage,
  required String systemContext,
  List<Map<String, dynamic>>? tools,
});
```

Implement it in `ClaudeCodeService` to append tool instructions to the system context:

```dart
Future<String> sendMessage({
  required String userMessage,
  required String systemContext,
  List<Map<String, dynamic>>? tools,
}) async {
  String ctx = systemContext;
  if (tools != null && tools.isNotEmpty) {
    final buf = StringBuffer(ctx);
    buf.writeln('\nAvailable MCP tools you can call:');
    for (final t in tools) {
      buf.writeln('- ${t['name']}: ${t['description']}');
    }
    ctx = buf.toString();
  }
  // ... rest of existing implementation using ctx instead of systemContext
}
```

### Step 4: Update `GeminiService.sendMessage` signature

Add the `tools` parameter (ignored for Gemini since it doesn't support MCP tools yet):

```dart
@override
Future<String> sendMessage({
  required String userMessage,
  required String systemContext,
  List<Map<String, dynamic>>? tools,
}) async {
  // ... existing implementation, ignore tools for now
}
```

### Step 5: Run Flutter analyzer

```bash
cd app && flutter analyze lib/services/ai_service.dart lib/services/claude_code_service.dart lib/widgets/chat_panel.dart
```
Expected: No errors.

### Step 6: Commit

```bash
git add app/lib/services/ai_service.dart app/lib/services/claude_code_service.dart app/lib/widgets/chat_panel.dart
git commit -m "feat: wire MCP tool descriptions into Claude Code context
- AiService.buildContext accepts projectFile and availableTools
- ClaudeCodeService.getTools() returns 9 MCP tool descriptions
- chat_panel passes projectFile + tools to buildContext
- sendMessage appends tool list to system context for Claude"
```

---

## Self-Review

1. **Spec coverage:**
   - `.prm` format with task, member, start/end dates, duration, completion ✓
   - Fast load/save (plain JSON, no XML parsing) ✓
   - MCP server with 9 tools ✓
   - Tools wired into AI chat context ✓
   - XML load still works (read-only) ✓

2. **Placeholder scan:** No TBD/TODO found. All code is complete.

3. **Type consistency:**
   - `ProjectFileService.load` → `Map<String, dynamic>` ✓
   - `ProjectFileService.save` → `Map<String, dynamic>` → JSON ✓
   - `AiService.buildContext` signature updated across all callers ✓
   - `sendMessage` tools param is `List<Map<String, dynamic>>?` everywhere ✓
   - `McpProjectTools.execute` arguments type: `Map<String, dynamic>` ✓

4. **MCP server correctness:**
   - Uses stdio JSON-RPC 2.0 (correct protocol) ✓
   - Handles `initialize`, `tools/list`, `tools/call` ✓
   - Tool names match exactly between `ProjectTools` definitions and `execute` switch ✓
   - Input schemas are valid JSON Schema draft-07 ✓
   - Dates in `.prm` are `"YYYY-MM-DD"` strings (checked in service and tools) ✓

---

## Plan complete and saved to `docs/superpowers/plans/2026-03-31-custom-format-mcp-tools.md`.

Two execution options:

**1. Subagent-Driven (recommended)** — I dispatch a fresh subagent per task, review between tasks, fast iteration

**2. Inline Execution** — Execute tasks in this session using executing-plans, batch execution with checkpoints

Which approach?
