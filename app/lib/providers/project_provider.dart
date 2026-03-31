import 'package:flutter/foundation.dart';
import 'package:hive_flutter/hive_flutter.dart';
import '../models/project.dart';
import '../models/task.dart';
import '../models/resource.dart';
import '../models/assignment.dart';
import '../models/days_off.dart';
import '../services/ms_project_parser.dart';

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

  DateTime _filterAnchorDate = _currentWeekMonday();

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

  List<Task> get filteredTasks => _currentTasks.where((t) {
        if (t.startDate == null && t.finishDate == null) return false;
        final start = t.startDate ?? t.finishDate!;
        final end = t.finishDate ?? t.startDate!;
        return !end.isBefore(filterWindowStart) &&
            !start.isAfter(filterWindowEnd);
      }).toList();

  Map<String, DaysOff> get currentDaysOff {
    if (!_initialized) return {};
    return {
      for (final d in _daysOffBox.values
          .where((d) => _currentResources.any((r) => r.id == d.resourceId)))
        d.resourceId: d
    };
  }

  /// Sets the filter anchor to the Monday of the week containing the earliest
  /// task start date.  Falls back to the current week when the list is empty.
  void _anchorFilterToTasks(List<Task> tasks) {
    final starts = tasks
        .where((t) => t.startDate != null)
        .map((t) => t.startDate!)
        .toList();
    if (starts.isEmpty) return;
    final earliest = starts.reduce((a, b) => a.isBefore(b) ? a : b);
    final d = DateTime(earliest.year, earliest.month, earliest.day);
    _filterAnchorDate = d.subtract(Duration(days: d.weekday - 1));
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

        // Load resources
        _currentResources = _resourcesBox.values
            .where((r) => r.projectId == projectId)
            .toList();

        // Load assignments
        _currentAssignments = _assignmentsBox.values
            .where((a) => _currentTasks.any((t) => t.id == a.taskId))
            .toList();

        _anchorFilterToTasks(_currentTasks);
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
        print('PROVIDER DEBUG: Result keys: ${result.keys.toList()}');
        final project = result['project'] as Project;
        final tasks = result['tasks'] as List<Task>?;
        print('PROVIDER DEBUG: Tasks from result: $tasks (${tasks?.length ?? 0} items)');
        final resources = result['resources'] as List<Resource>?;
        print('PROVIDER DEBUG: Resources from result: $resources (${resources?.length ?? 0} items)');

        final daysOff = result['daysOff'] as List<DaysOff>?;
        final assignments = result['assignments'] as List<Assignment>?;
        await _saveProject(project, tasks: tasks, resources: resources, daysOff: daysOff);

        // Load into current view
        _currentProject = project;
        _currentTasks = tasks ?? [];
        _currentResources = resources ?? [];
        _currentAssignments = assignments ?? [];

        // Auto-anchor the filter to the Monday of the week containing the
        // project's earliest task start date, so the Team Planner shows data.
        _anchorFilterToTasks(_currentTasks);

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

  /// Save a project and its related data to storage
  Future<void> _saveProject(Project project, {List<Task>? tasks, List<Resource>? resources, List<DaysOff>? daysOff}) async {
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

    // Save days off
    if (daysOff != null) {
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

    // Delete related tasks, resources, and assignments
    for (var task in _tasksBox.values.where((t) => t.projectId == projectId)) {
      await _tasksBox.delete(task.id);
    }
    for (var resource in _resourcesBox.values.where((r) => r.projectId == projectId)) {
      await _resourcesBox.delete(resource.id);
    }
    for (var assignment in _assignmentsBox.values.where((a) =>
        _currentTasks.any((t) => t.id == a.taskId && t.projectId == projectId))) {
      await _assignmentsBox.delete(assignment.id);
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

  /// Clear the current project
  void clearCurrentProject() {
    _currentProject = null;
    _currentTasks = [];
    _currentResources = [];
    _currentAssignments = [];
    notifyListeners();
  }

  /// Clear error message
  void clearError() {
    _errorMessage = null;
    notifyListeners();
  }

  @override
  void dispose() {
    _projectsBox.close();
    _tasksBox.close();
    _resourcesBox.close();
    _assignmentsBox.close();
    _daysOffBox.close();
    super.dispose();
  }
}
