import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:hive_flutter/hive_flutter.dart';
import '../models/project.dart';
import '../models/task.dart';
import '../models/resource.dart';
import '../models/assignment.dart';
import '../models/days_off.dart';
import '../services/ms_project_parser.dart';
import '../services/current_project_sink.dart';

/// Provider for managing project state
class ProjectProvider with ChangeNotifier {
  static const String _projectsBoxName = 'projects';
  static const String _tasksBoxName = 'tasks';
  static const String _resourcesBoxName = 'resources';
  static const String _assignmentsBoxName = 'assignments';

  late Box<Project> _projectsBox;
  late Box<Task> _tasksBox;
  late Box<Resource> _resourcesBox;
  late Box<Assignment> _assignmentsBox;
  late Box<DaysOff> _daysOffBox;
  bool _initialized = false;

  List<Project> _projects = [];
  Project? _currentProject;
  List<Task> _currentTasks = [];
  List<Resource> _currentResources = [];
  List<Assignment> _currentAssignments = [];

  bool _isLoading = false;
  String? _errorMessage;

  StreamSubscription<FileSystemEvent>? _fileWatcher;
  Timer? _reloadDebounce;

  DateTime _filterAnchorDate = _currentWeekMonday();

  late List<Task> _cachedFilteredTasks;
  late Map<String, DaysOff> _cachedDaysOff;
  bool _filterCacheValid = false;
  bool _daysOffCacheValid = false;

  static DateTime _currentWeekMonday() {
    final now = DateTime.now();
    final d = DateTime(now.year, now.month, now.day);
    return d.subtract(Duration(days: d.weekday - 1));
  }

  // Getters
  List<Project> get projects => List.unmodifiable(_projects);
  Project? get currentProject => _currentProject;
  List<Task> get currentTasks => List.unmodifiable(_currentTasks);
  List<Resource> get currentResources => List.unmodifiable(_currentResources);
  List<Assignment> get currentAssignments => List.unmodifiable(_currentAssignments);
  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;
  bool get hasCurrentProject => _currentProject != null;

  DateTime get filterAnchorDate => _filterAnchorDate;
  DateTime get filterWindowStart =>
      _filterAnchorDate.subtract(const Duration(days: 14));
  DateTime get filterWindowEnd =>
      _filterAnchorDate.add(const Duration(days: 14));

  List<Task> get filteredTasks {
    if (!_filterCacheValid) {
      _cachedFilteredTasks = _currentTasks.where((t) {
        if (t.startDate == null && t.finishDate == null) return false;
        final rawStart = t.startDate ?? t.finishDate!;
        final rawEnd = t.finishDate ?? t.startDate!;
        // Normalize to midnight to avoid time-component mismatches with window bounds
        final start = DateTime(rawStart.year, rawStart.month, rawStart.day);
        final end = DateTime(rawEnd.year, rawEnd.month, rawEnd.day);
        return !end.isBefore(filterWindowStart) && !start.isAfter(filterWindowEnd);
      }).toList();
      _filterCacheValid = true;
    }
    return _cachedFilteredTasks;
  }

  Map<String, DaysOff> get currentDaysOff {
    if (!_initialized) return {};
    if (!_daysOffCacheValid) {
      _cachedDaysOff = {
        for (final d in _daysOffBox.values
            .where((d) => _currentResources.any((r) => r.id == d.resourceId)))
          d.resourceId: d
      };
      _daysOffCacheValid = true;
    }
    return _cachedDaysOff;
  }

  /// Resets the filter anchor to the Monday of the current week, so the
  /// visible window is centered on Today (same effect as pressing the Today
  /// button). Used when loading a project so the view always opens on Today.
  void _anchorFilterToToday() {
    _filterAnchorDate = _currentWeekMonday();
    _filterCacheValid = false;
  }

  void shiftFilter(int weeks) {
    _filterAnchorDate =
        _filterAnchorDate.add(Duration(days: weeks * 7));
    _filterCacheValid = false;
    notifyListeners();
  }

  void resetFilterToCurrentWeek() {
    _filterAnchorDate = _currentWeekMonday();
    _filterCacheValid = false;
    notifyListeners();
  }

  /// Initialize Hive boxes
  Future<void> initialize() async {
    _isLoading = true;
    notifyListeners();

    try {
      await Hive.initFlutter();

      if (!Hive.isAdapterRegistered(0)) {
        Hive.registerAdapter(ProjectAdapter());       // typeId: 0
      }
      if (!Hive.isAdapterRegistered(1)) {
        Hive.registerAdapter(TaskTypeAdapter());      // typeId: 1
      }
      if (!Hive.isAdapterRegistered(2)) {
        Hive.registerAdapter(TaskConstraintAdapter()); // typeId: 2
      }
      if (!Hive.isAdapterRegistered(3)) {
        Hive.registerAdapter(TaskAdapter());          // typeId: 3
      }
      if (!Hive.isAdapterRegistered(4)) {
        Hive.registerAdapter(ResourceAdapter());      // typeId: 4
      }
      if (!Hive.isAdapterRegistered(5)) {
        Hive.registerAdapter(ResourceTypeAdapter());  // typeId: 5
      }
      if (!Hive.isAdapterRegistered(6)) {
        Hive.registerAdapter(AssignmentAdapter());    // typeId: 6
      }
      if (!Hive.isAdapterRegistered(7)) {
        Hive.registerAdapter(DaysOffAdapter());       // typeId: 7
      }

      _projectsBox = await Hive.openBox<Project>(_projectsBoxName);
      _tasksBox = await Hive.openBox<Task>(_tasksBoxName);
      _resourcesBox = await Hive.openBox<Resource>(_resourcesBoxName);
      _assignmentsBox = await Hive.openBox<Assignment>(_assignmentsBoxName);
      _daysOffBox = await Hive.openBox<DaysOff>('days_off');
      _initialized = true;

      _loadProjects();
    } catch (e) {
      _errorMessage = 'Failed to initialize: $e';
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  /// Load all projects from storage
  void _loadProjects() {
    _projects = _projectsBox.values.toList();
  }

  /// Load a project and its related data
  Future<void> loadProject(String projectId) async {
    if (!_initialized) return;
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      _currentProject = _projectsBox.get(projectId);

      if (_currentProject != null) {
        // Load tasks
        _currentTasks = _tasksBox.values
            .where((t) => t.projectId == projectId)
            .toList();
        _filterCacheValid = false;

        // Load resources
        _currentResources = _resourcesBox.values
            .where((r) => r.projectId == projectId)
            .toList();
        _daysOffCacheValid = false;

        // Load assignments
        _currentAssignments = _assignmentsBox.values
            .where((a) => _currentTasks.any((t) => t.id == a.taskId))
            .toList();

        _anchorFilterToToday();

        // Start watching the source XML file for external changes
        if (_currentProject!.filePath != null) {
          _watchFile(_currentProject!.filePath!);
        }

        await CurrentProjectSink.write(_currentProject!.filePath);
      }
    } catch (e) {
      _errorMessage = 'Failed to load project: $e';
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  /// Parse and load a Microsoft Project file
  Future<bool> loadMsProjectFile(String filePath) async {
    if (!_initialized) {
      _errorMessage = 'Storage not ready yet. Please try again.';
      return false;
    }
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final fileType = MsProjectParser.getFileType(filePath);

      if (fileType == 'xml') {
        final result = await MsProjectParser.parseXmlFile(filePath);
        final project = result['project'] as Project;
        final tasks = result['tasks'] as List<Task>?;
        final resources = result['resources'] as List<Resource>?;

        final daysOff = result['daysOff'] as List<DaysOff>?;
        final assignments = result['assignments'] as List<Assignment>?;
        await _saveProject(project, tasks: tasks, resources: resources, assignments: assignments, daysOff: daysOff);

        // Load into current view
        _currentProject = project;
        _currentTasks = tasks ?? [];
        _currentResources = resources ?? [];
        _currentAssignments = assignments ?? [];
        _filterCacheValid = false;
        _daysOffCacheValid = false;

        // Anchor the filter at the current week so the view opens on Today
        // (same effect as pressing the Today button).
        _anchorFilterToToday();

        _watchFile(filePath);

        await CurrentProjectSink.write(filePath);

        return true;
      } else {
        _errorMessage = '.mpp format is not yet supported. Please use .xml files.';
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

  /// Load a Microsoft Project file from raw bytes (used on web where file path is unavailable).
  Future<bool> loadMsProjectFileFromBytes(String fileName, Uint8List bytes) async {
    if (!_initialized) {
      _errorMessage = 'Storage not ready yet. Please try again.';
      return false;
    }
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final content = String.fromCharCodes(bytes);
      final result = await compute(
        (String xml) => MsProjectParser.parseXmlString(xml),
        content,
      );
      final project = result['project'] as Project;
      final tasks = result['tasks'] as List<Task>?;
      final resources = result['resources'] as List<Resource>?;
      final daysOff = result['daysOff'] as List<DaysOff>?;
      final assignments = result['assignments'] as List<Assignment>?;
      await _saveProject(project, tasks: tasks, resources: resources, assignments: assignments, daysOff: daysOff);

      _currentProject = project;
      _currentTasks = tasks ?? [];
      _currentResources = resources ?? [];
      _currentAssignments = assignments ?? [];
      _filterCacheValid = false;
      _daysOffCacheValid = false;
      _anchorFilterToToday();

      return true;
    } catch (e) {
      _errorMessage = 'Failed to load file: $e';
      return false;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  /// Save a project and its related data to storage
  Future<void> _saveProject(Project project, {List<Task>? tasks, List<Resource>? resources, List<Assignment>? assignments, List<DaysOff>? daysOff}) async {
    // Save project
    await _projectsBox.put(project.id, project);

    // Save tasks
    if (tasks != null) {
      for (final task in tasks) {
        await _tasksBox.put(task.id, task);
      }
    }

    // Save resources
    if (resources != null) {
      for (final resource in resources) {
        await _resourcesBox.put(resource.id, resource);
      }
    }

    // Save assignments
    if (assignments != null) {
      for (final assignment in assignments) {
        await _assignmentsBox.put(assignment.id, assignment);
      }
    }

    // Save days off — clear ALL stale entries first so data from a previously
    // loaded project (which may share resource UIDs) does not bleed through.
    if (daysOff != null) {
      await _daysOffBox.clear();
      for (final d in daysOff) {
        await _daysOffBox.put(d.resourceId, d);
      }
    }

    _loadProjects();
  }

  /// Create a new empty project
  Future<Project> createProject({String? name}) async {
    final project = Project.create();
    if (name != null) {
      project.name = name;
    }
    await _projectsBox.put(project.id, project);
    _loadProjects();
    return project;
  }

  /// Delete a project
  Future<void> deleteProject(String projectId) async {
    await _projectsBox.delete(projectId);

    // Collect task IDs for this project before deleting
    final projectTaskIds = _tasksBox.values
        .where((t) => t.projectId == projectId)
        .map((t) => t.id)
        .toSet();

    // Delete related tasks
    for (final taskId in projectTaskIds) {
      await _tasksBox.delete(taskId);
    }
    // Delete related resources
    for (var resource in _resourcesBox.values.where((r) => r.projectId == projectId)) {
      await _resourcesBox.delete(resource.id);
    }
    // Delete related assignments (using the task IDs we collected)
    for (var assignment in _assignmentsBox.values.where((a) =>
        projectTaskIds.contains(a.taskId))) {
      await _assignmentsBox.delete(assignment.id);
    }
    // Delete related days off
    final projectResourceIds = _resourcesBox.values
        .where((r) => r.projectId == projectId)
        .map((r) => r.id)
        .toSet();
    for (var d in _daysOffBox.values.where((d) =>
        projectResourceIds.contains(d.resourceId))) {
      await _daysOffBox.delete(d.resourceId);
    }

    if (_currentProject?.id == projectId) {
      _currentProject = null;
      _currentTasks = [];
      _currentResources = [];
      _currentAssignments = [];
    }

    _loadProjects();
    notifyListeners();
  }

  /// Update the current project
  Future<void> updateProject(Project project) async {
    await _projectsBox.put(project.id, project);
    _currentProject = project;
    notifyListeners();
  }

  /// Watch the XML file for external changes and auto-reload.
  void _watchFile(String filePath) {
    if (kIsWeb) return;
    _stopWatching();
    final file = File(filePath);
    if (!file.existsSync()) return;
    // Watch the parent directory — more reliable on Windows
    final dir = file.parent;
    final fileName = file.uri.pathSegments.last;
    _fileWatcher = dir.watch().listen((event) {
      if (event.path.endsWith(fileName)) {
        _reloadDebounce?.cancel();
        _reloadDebounce = Timer(const Duration(milliseconds: 500), () {
          _reloadCurrentFile();
        });
      }
    });
  }

  void _stopWatching() {
    _reloadDebounce?.cancel();
    _reloadDebounce = null;
    _fileWatcher?.cancel();
    _fileWatcher = null;
  }

  /// Re-parse the current project's XML file and refresh the view.
  /// Can be called externally (e.g. after AI/MCP tool updates the file).
  Future<void> reloadFromFile() => _reloadCurrentFile();

  Future<void> _reloadCurrentFile() async {
    final currentId = _currentProject?.id;
    final path = _currentProject?.filePath;
    if (currentId == null || path == null || !File(path).existsSync()) return;

    try {
      final content = await File(path).readAsString();
      final result = MsProjectParser.parseXmlString(content, path);
      final project = result['project'] as Project;
      final tasks = result['tasks'] as List<Task>? ?? [];
      final resources = result['resources'] as List<Resource>? ?? [];
      final assignments = result['assignments'] as List<Assignment>? ?? [];
      final daysOff = result['daysOff'] as List<DaysOff>? ?? [];

      // Reuse the existing project ID so Hive updates in-place
      project.id = currentId;
      for (final t in tasks) {
        t.projectId = currentId;
      }
      for (final r in resources) {
        r.projectId = currentId;
      }

      await _saveProject(project,
          tasks: tasks,
          resources: resources,
          assignments: assignments,
          daysOff: daysOff);

      _currentProject = project;
      _currentTasks = tasks;
      _currentResources = resources;
      _currentAssignments = assignments;
      _filterCacheValid = false;
      _daysOffCacheValid = false;
      notifyListeners();
    } catch (e) {
      debugPrint('File watcher reload failed: $e');
    }
  }

  /// Clear the current project
  void clearCurrentProject() {
    _stopWatching();
    _currentProject = null;
    _currentTasks = [];
    _currentResources = [];
    _currentAssignments = [];
    _filterCacheValid = false;
    _daysOffCacheValid = false;
    CurrentProjectSink.write(null);
    notifyListeners();
  }

  /// Clear error message
  void clearError() {
    _errorMessage = null;
    notifyListeners();
  }

  @override
  void dispose() {
    _stopWatching();
    _projectsBox.close();
    _tasksBox.close();
    _resourcesBox.close();
    _assignmentsBox.close();
    _daysOffBox.close();
    super.dispose();
  }
}
