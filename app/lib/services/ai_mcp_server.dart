import 'dart:convert';
import 'dart:io';
import 'package:hive_flutter/hive_flutter.dart';
import '../models/project.dart';
import '../models/task.dart';
import '../models/resource.dart';
import '../models/assignment.dart';

/// MCP Server for Project Management AI Agent
/// This service exposes project data to AI agents through a simple protocol
class AIMcpServer {
  static const String _projectsBoxName = 'projects';
  static const String _tasksBoxName = 'tasks';
  static const String _resourcesBoxName = 'resources';
  static const String _assignmentsBoxName = 'assignments';

  late Box<Project> _projectsBox;
  late Box<Task> _tasksBox;
  late Box<Resource> _resourcesBox;
  late Box<Assignment> _assignmentsBox;

  bool _isInitialized = false;

  /// Initialize the MCP server
  Future<bool> initialize() async {
    try {
      await Hive.initFlutter();

      // Register adapters
      Hive.registerAdapter(ProjectAdapter());
      Hive.registerAdapter(TaskAdapter());
      Hive.registerAdapter(TaskConstraintAdapter());
      Hive.registerAdapter(TaskTypeAdapter());
      Hive.registerAdapter(ResourceAdapter());
      Hive.registerAdapter(ResourceTypeAdapter());
      Hive.registerAdapter(AssignmentAdapter());

      // Open boxes
      _projectsBox = await Hive.openBox<Project>(_projectsBoxName);
      _tasksBox = await Hive.openBox<Task>(_tasksBoxName);
      _resourcesBox = await Hive.openBox<Resource>(_resourcesBoxName);
      _assignmentsBox = await Hive.openBox<Assignment>(_assignmentsBoxName);

      _isInitialized = true;
      return true;
    } catch (e) {
      print('Failed to initialize MCP server: $e');
      return false;
    }
  }

  /// Handle an MCP request from AI agent
  Future<Map<String, dynamic>> handleRequest(Map<String, dynamic> request) async {
    if (!_isInitialized) {
      await initialize();
    }

    final method = request['method'] as String?;
    final params = request['params'] as Map<String, dynamic>? ?? {};
    final requestId = request['id'];

    try {
      Map<String, dynamic>? result;

      switch (method) {
        case 'list_projects':
          result = await _listProjects();
          break;

        case 'get_project':
          result = await _getProject(params['projectId'] as String?);
          break;

        case 'get_tasks':
          result = await _getTasks(params['projectId'] as String?);
          break;

        case 'get_resources':
          result = await _getResources(params['projectId'] as String?);
          break;

        case 'get_task':
          result = await _getTask(params['taskId'] as String?);
          break;

        case 'create_task':
          result = await _createTask(params);
          break;

        case 'update_task':
          result = await _updateTask(params);
          break;

        case 'delete_task':
          result = await _deleteTask(params['taskId'] as String?);
          break;

        case 'create_resource':
          result = await _createResource(params);
          break;

        case 'update_resource':
          result = await _updateResource(params);
          break;

        case 'assign_resource':
          result = await _assignResource(params);
          break;

        case 'get_project_summary':
          result = await _getProjectSummary(params['projectId'] as String?);
          break;

        case 'get_task_dependencies':
          result = await _getTaskDependencies(params['projectId'] as String?);
          break;

        case 'get_project_statistics':
          result = await _getProjectStatistics(params['projectId'] as String?);
          break;

        default:
          return _errorResponse(requestId, 'Method not found: $method');
      }

      return _successResponse(requestId, result);
    } catch (e) {
      return _errorResponse(requestId, 'Error: $e');
    }
  }

  /// List all available projects
  Future<Map<String, dynamic>> _listProjects() async {
    final projects = _projectsBox.values.map((p) => p.toJson()).toList();
    return {'projects': projects};
  }

  /// Get a specific project
  Future<Map<String, dynamic>> _getProject(String? projectId) async {
    if (projectId == null) {
      throw ArgumentError('projectId is required');
    }

    final project = _projectsBox.get(projectId);
    if (project == null) {
      throw Exception('Project not found: $projectId');
    }

    return project.toJson();
  }

  /// Get all tasks for a project
  Future<Map<String, dynamic>> _getTasks(String? projectId) async {
    if (projectId == null) {
      throw ArgumentError('projectId is required');
    }

    final tasks = _tasksBox.values
        .where((t) => t.projectId == projectId)
        .map((t) => t.toJson())
        .toList();

    return {'tasks': tasks};
  }

  /// Get all resources for a project
  Future<Map<String, dynamic>> _getResources(String? projectId) async {
    if (projectId == null) {
      throw ArgumentError('projectId is required');
    }

    final resources = _resourcesBox.values
        .where((r) => r.projectId == projectId)
        .map((r) => r.toJson())
        .toList();

    return {'resources': resources};
  }

  /// Get a specific task
  Future<Map<String, dynamic>> _getTask(String? taskId) async {
    if (taskId == null) {
      throw ArgumentError('taskId is required');
    }

    final task = _tasksBox.get(taskId);
    if (task == null) {
      throw Exception('Task not found: $taskId');
    }

    return task.toJson();
  }

  /// Create a new task
  Future<Map<String, dynamic>> _createTask(Map<String, dynamic> params) async {
    final projectId = params['projectId'] as String?;
    if (projectId == null) {
      throw ArgumentError('projectId is required');
    }

    // Verify project exists
    final project = _projectsBox.get(projectId);
    if (project == null) {
      throw Exception('Project not found: $projectId');
    }

    final task = Task(
      id: params['taskId'] as String? ?? _generateId('task'),
      projectId: projectId,
      name: params['name'] as String? ?? 'New Task',
      durationDays: params['durationDays'] as int? ?? 1,
      work: params['work'] as int?,
      startDate: _parseDateTime(params['startDate'] as String?),
      finishDate: _parseDateTime(params['finishDate'] as String?),
      isMilestone: params['isMilestone'] as bool? ?? false,
      constraintType: _parseTaskConstraint(params['constraintType'] as String?),
    );

    await _tasksBox.put(task.id, task);

    // Update project's task list
    final updatedProject = project..taskIds = [...project.taskIds, task.id];
    await _projectsBox.put(projectId, updatedProject);

    return task.toJson();
  }

  /// Update an existing task
  Future<Map<String, dynamic>> _updateTask(Map<String, dynamic> params) async {
    final taskId = params['taskId'] as String?;
    if (taskId == null) {
      throw ArgumentError('taskId is required');
    }

    final existingTask = _tasksBox.get(taskId);
    if (existingTask == null) {
      throw Exception('Task not found: $taskId');
    }

    final updatedTask = existingTask.copyWith(
      name: params['name'] as String?,
      durationDays: params['durationDays'] as int?,
      work: params['work'] as int?,
      startDate: _parseDateTime(params['startDate'] as String?),
      finishDate: _parseDateTime(params['finishDate'] as String?),
      percentComplete: params['percentComplete'] as int?,
      isMilestone: params['isMilestone'] as bool?,
      notes: params['notes'] as String?,
      priority: params['priority'] as int?,
    );

    await _tasksBox.put(taskId, updatedTask);

    return updatedTask.toJson();
  }

  /// Delete a task
  Future<Map<String, dynamic>> _deleteTask(String? taskId) async {
    if (taskId == null) {
      throw ArgumentError('taskId is required');
    }

    final task = _tasksBox.get(taskId);
    if (task == null) {
      throw Exception('Task not found: $taskId');
    }

    await _tasksBox.delete(taskId);

    // Update project's task list
    final project = _projectsBox.get(task.projectId);
    if (project != null) {
      project.taskIds.remove(taskId);
      await _projectsBox.put(task.projectId, project);
    }

    return {'deleted': true, 'taskId': taskId};
  }

  /// Create a new resource
  Future<Map<String, dynamic>> _createResource(Map<String, dynamic> params) async {
    final projectId = params['projectId'] as String?;
    if (projectId == null) {
      throw ArgumentError('projectId is required');
    }

    final project = _projectsBox.get(projectId);
    if (project == null) {
      throw Exception('Project not found: $projectId');
    }

    final resource = Resource(
      id: params['resourceId'] as String? ?? _generateId('res'),
      projectId: projectId,
      name: params['name'] as String? ?? 'New Resource',
      type: _parseResourceType(params['type'] as String?),
      email: params['email'] as String?,
      standardRate: params['standardRate'] as int?,
    );

    await _resourcesBox.put(resource.id, resource);

    // Update project's resource list
    final updatedProject = project..resourceIds = [...project.resourceIds, resource.id];
    await _projectsBox.put(projectId, updatedProject);

    return resource.toJson();
  }

  /// Update an existing resource
  Future<Map<String, dynamic>> _updateResource(Map<String, dynamic> params) async {
    final resourceId = params['resourceId'] as String?;
    if (resourceId == null) {
      throw ArgumentError('resourceId is required');
    }

    final existingResource = _resourcesBox.get(resourceId);
    if (existingResource == null) {
      throw Exception('Resource not found: $resourceId');
    }

    final updatedResource = existingResource.copyWith(
      name: params['name'] as String?,
      email: params['email'] as String?,
      standardRate: params['standardRate'] as int?,
      maxUnits: params['maxUnits'] as int?,
    );

    await _resourcesBox.put(resourceId, updatedResource);

    return updatedResource.toJson();
  }

  /// Assign a resource to a task
  Future<Map<String, dynamic>> _assignResource(Map<String, dynamic> params) async {
    final taskId = params['taskId'] as String?;
    final resourceId = params['resourceId'] as String?;

    if (taskId == null || resourceId == null) {
      throw ArgumentError('taskId and resourceId are required');
    }

    // Verify task and resource exist
    final task = _tasksBox.get(taskId);
    final resource = _resourcesBox.get(resourceId);

    if (task == null) {
      throw Exception('Task not found: $taskId');
    }
    if (resource == null) {
      throw Exception('Resource not found: $resourceId');
    }

    // Create assignment
    final assignment = Assignment(
      id: _generateId('assign'),
      taskId: taskId,
      resourceId: resourceId,
      units: params['units'] as int? ?? 100,
      work: params['work'] as int?,
    );

    await _assignmentsBox.put(assignment.id, assignment);

    // Update resource's task list
    final updatedResource = resource..taskIds = [...resource.taskIds, taskId];
    await _resourcesBox.put(resourceId, updatedResource);

    return assignment.toJson();
  }

  /// Get a summary of the project
  Future<Map<String, dynamic>> _getProjectSummary(String? projectId) async {
    if (projectId == null) {
      throw ArgumentError('projectId is required');
    }

    final project = _projectsBox.get(projectId);
    if (project == null) {
      throw Exception('Project not found: $projectId');
    }

    final tasks = _tasksBox.values
        .where((t) => t.projectId == projectId)
        .toList();

    final completedTasks = tasks.where((t) => (t.percentComplete ?? 0) == 100).length;
    final inProgressTasks = tasks.where((t) =>
        (t.percentComplete ?? 0) > 0 && (t.percentComplete ?? 0) < 100).length;
    final notStartedTasks = tasks.where((t) => (t.percentComplete ?? 0) == 0).length;

    final totalDuration = tasks.fold<int>(0, (sum, t) => sum + t.durationDays);
    final totalWork = tasks.fold<int>(0, (sum, t) => sum + (t.work ?? 0));

    return {
      'project': project.toJson(),
      'summary': {
        'totalTasks': tasks.length,
        'completedTasks': completedTasks,
        'inProgressTasks': inProgressTasks,
        'notStartedTasks': notStartedTasks,
        'totalDuration': totalDuration,
        'totalWork': totalWork,
        'completionRate': tasks.isNotEmpty
            ? (completedTasks / tasks.length * 100).toStringAsFixed(1)
            : '0.0',
      },
    };
  }

  /// Get task dependencies for a project
  Future<Map<String, dynamic>> _getTaskDependencies(String? projectId) async {
    if (projectId == null) {
      throw ArgumentError('projectId is required');
    }

    final tasks = _tasksBox.values
        .where((t) => t.projectId == projectId)
        .toList();

    final dependencies = <String, List<String>>{};

    for (final task in tasks) {
      if (task.predecessorIds != null && task.predecessorIds!.isNotEmpty) {
        dependencies[task.id] = task.predecessors;
      }
    }

    return {'dependencies': dependencies};
  }

  /// Get project statistics
  Future<Map<String, dynamic>> _getProjectStatistics(String? projectId) async {
    if (projectId == null) {
      throw ArgumentError('projectId is required');
    }

    final project = _projectsBox.get(projectId);
    if (project == null) {
      throw Exception('Project not found: $projectId');
    }

    final tasks = _tasksBox.values
        .where((t) => t.projectId == projectId)
        .toList();

    final resources = _resourcesBox.values
        .where((r) => r.projectId == projectId)
        .toList();

    final criticalTasks = tasks.where((t) => t.isCritical).length;
    final milestones = tasks.where((t) => t.isMilestone).length;
    final summaryTasks = tasks.where((t) => t.isSummary).length;

    final totalCost = tasks.fold<int>(0, (sum, t) => sum + (t.cost ?? 0));
    final totalActualCost = tasks.fold<int>(0, (sum, t) => sum + (t.actualCost ?? 0));

    return {
      'project': project.toJson(),
      'statistics': {
        'taskCount': tasks.length,
        'resourceCount': resources.length,
        'criticalTasks': criticalTasks,
        'milestones': milestones,
        'summaryTasks': summaryTasks,
        'totalCost': totalCost,
        'actualCost': totalActualCost,
        'remainingCost': totalCost - totalActualCost,
      },
    };
  }

  // Helper methods

  Map<String, dynamic> _successResponse(dynamic requestId, Map<String, dynamic> result) {
    return {
      'jsonrpc': '2.0',
      'id': requestId,
      'result': result,
    };
  }

  Map<String, dynamic> _errorResponse(dynamic requestId, String error) {
    return {
      'jsonrpc': '2.0',
      'id': requestId,
      'error': {'code': -1, 'message': error},
    };
  }

  String _generateId(String prefix) {
    return '${prefix}_${DateTime.now().millisecondsSinceEpoch}';
  }

  DateTime? _parseDateTime(String? value) {
    if (value == null || value.isEmpty) return null;
    try {
      return DateTime.parse(value);
    } catch (e) {
      return null;
    }
  }

  TaskConstraint _parseTaskConstraint(String? value) {
    switch (value?.toLowerCase()) {
      case 'aslateaspossible':
      case 'alap':
        return TaskConstraint.asLateAsPossible;
      case 'muststarton':
        return TaskConstraint.mustStartOn;
      case 'mustfinishon':
        return TaskConstraint.mustFinishOn;
      case 'startnoearlierthan':
      case 'snet':
        return TaskConstraint.startNoEarlierThan;
      case 'startnolaterthan':
      case 'snlt':
        return TaskConstraint.startNoLaterThan;
      case 'finishnoearlierthan':
      case 'fnet':
        return TaskConstraint.finishNoEarlierThan;
      case 'finishnolaterthan':
      case 'fnlt':
        return TaskConstraint.finishNoLaterThan;
      default:
        return TaskConstraint.asSoonAsPossible;
    }
  }

  ResourceType _parseResourceType(String? value) {
    switch (value?.toLowerCase()) {
      case '1':
      case '2':
        return ResourceType.backup;
      default:
        return ResourceType.member;
    }
  }
}
