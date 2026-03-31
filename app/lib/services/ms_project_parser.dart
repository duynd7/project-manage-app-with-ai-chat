import 'dart:io';
import 'dart:typed_data';
import 'package:xml/xml.dart';
import '../models/project.dart';
import '../models/task.dart';
import '../models/resource.dart';
import '../models/assignment.dart';
import '../models/days_off.dart';

/// Service for parsing Microsoft Project files (.xml and .mpp formats)
class MsProjectParser {
  static const String _namespace = 'http://schemas.microsoft.com/project';
  /// Parse a Microsoft Project XML file and return a Project object
  static Future<Map<String, dynamic>> parseXmlFile(String filePath) async {
    final file = File(filePath);
    if (!await file.exists()) {
      throw FileSystemException('File not found', filePath);
    }

    final content = await file.readAsString();
    return parseXmlString(content, filePath);
  }

  /// Parse a Microsoft Project XML string and return a Project object with tasks and resources
  static Map<String, dynamic> parseXmlString(String xmlContent, [String? filePath]) {
    final document = XmlDocument.parse(xmlContent);
    final root = document.rootElement;

    // Use root as project element directly (entire file is the Project)
    final projectElement = root;

    // Parse project metadata
    final project = _parseProject(projectElement, filePath);

    // Parse tasks
    final tasks = _parseTasks(projectElement, project.id);
    project.taskIds = tasks.map((t) => t.id).toList();

    // Parse resources
    final resources = _parseResources(projectElement, project.id);
    project.resourceIds = resources.map((r) => r.id).toList();

    // Parse assignments
    final assignments = _parseAssignments(projectElement, tasks, resources);

    // Parse calendar exceptions → DaysOff per resource
    final calendarMap = _parseCalendarExceptions(projectElement);
    final daysOffList = <DaysOff>[];
    final resourcesEl = _findChildElement(projectElement, 'Resources');
    if (resourcesEl != null) {
      for (final resource in resources) {
        final uid = int.tryParse(resource.id.replaceFirst('res_', ''));
        if (uid == null) continue;
        for (final resEl in _findAllChildElements(resourcesEl, 'Resource')) {
          if (_getInt(resEl, 'UID') != uid) continue;
          final calUid = _getInt(resEl, 'CalendarUID');
          if (calUid != null && calendarMap.containsKey(calUid)) {
            daysOffList.add(DaysOff(
              resourceId: resource.id,
              dates: calendarMap[calUid]!,
            ));
          }
          break;
        }
      }
    }

    // Return project with all related data
    return {
      'project': project,
      'tasks': tasks,
      'resources': resources,
      'assignments': assignments,
      'daysOff': daysOffList,
    };
  }

  /// Find the Project element (handles different namespaces)
  static XmlElement? _findProjectElement(XmlElement root) {
    // Try without namespace first
    var project = root.findElements('Project').firstOrNull;
    if (project != null) return project;

    // Try with common Microsoft Project namespaces
    const namespaces = [
      'http://schemas.microsoft.com/project',
      'http://schemas.microsoft.com/project/2007',
      'http://schemas.microsoft.com/project/2010',
      'http://schemas.microsoft.com/project/2013',
      'http://schemas.microsoft.com/project/2016',
    ];

    for (final ns in namespaces) {
      project = root.findElements('Project', namespace: ns).firstOrNull;
      if (project != null) return project;
    }

    // Check if root itself is the Project element
    if (root.localName == 'Project') {
      return root;
    }

    return null;
  }

  /// Parse project metadata from Project element
  static Project _parseProject(XmlElement projectElement, String? filePath) {
    final name = _getText(projectElement, 'Name') ?? 'Untitled Project';
    final description = _getText(projectElement, 'Description');

    final startDate = _parseDateTime(_getText(projectElement, 'StartDate'));
    final finishDate = _parseDateTime(_getText(projectElement, 'FinishDate'));
    final baselineStart = _parseDateTime(_getText(projectElement, 'BaselineStartDate'));
    final baselineFinish = _parseDateTime(_getText(projectElement, 'BaselineFinishDate'));

    final statusDate = _parseDateTime(_getText(projectElement, 'StatusDate'))?.millisecondsSinceEpoch ??
        DateTime.now().millisecondsSinceEpoch;

    final currentDate = _parseDateTime(_getText(projectElement, 'CurrentDate'))?.millisecondsSinceEpoch;

    final author = _getText(projectElement, 'Author');
    final company = _getText(projectElement, 'Company');

    final lastModified = _parseDateTime(_getText(projectElement, 'LastSaved'));

    return Project(
      id: 'proj_${DateTime.now().millisecondsSinceEpoch}_${filePath.hashCode}',
      name: name,
      description: description,
      startDate: startDate ?? DateTime.now(),
      finishDate: finishDate,
      baselineStartDate: baselineStart,
      baselineFinishDate: baselineFinish,
      statusDate: statusDate,
      currentDate: currentDate,
      author: author,
      company: company,
      filePath: filePath,
      lastModified: lastModified,
    );
  }

  /// Parse all tasks from the Project element
  static List<Task> _parseTasks(XmlElement projectElement, String projectId) {
    // Find Tasks element with namespace handling
    final tasksElement = _findChildElement(projectElement, 'Tasks');
    if (tasksElement == null) {
      print('DEBUG: Tasks element not found');
      print('DEBUG: Project element has ${projectElement.childElements.length} children');
      for (final child in projectElement.childElements) {
        print('DEBUG: Child element: ${child.localName}');
      }
      return [];
    }

    // Find all Task elements with namespace handling
    final taskElements = _findAllChildElements(tasksElement, 'Task');
    print('DEBUG: Found ${taskElements.length} tasks');
    final tasks = <Task>[];

    for (final taskElement in taskElements) {
      try {
        final task = _parseTask(taskElement, projectId);
        tasks.add(task);
      } catch (e, s) {
        // Skip invalid tasks
        print('DEBUG: Failed to parse task: $e');
        print('DEBUG: Stack: $s');
        continue;
      }
    }

    print('DEBUG: Successfully parsed ${tasks.length} tasks');
    return tasks;
  }

  /// Parse a single Task element
  static Task _parseTask(XmlElement taskElement, String projectId) {
    print('DEBUG: _parseTask called for UID');
    final uid = _getInt(taskElement, 'UID');
    final name = _getText(taskElement, 'Name') ?? 'Unnamed Task';

    final wbs = _getInt(taskElement, 'WBS');
    final wbsString = _getText(taskElement, 'WBS');

    final startDate = _parseDateTime(_getText(taskElement, 'Start'));
    final finishDate = _parseDateTime(_getText(taskElement, 'Finish'));
    final baselineStart = _parseDateTime(_getText(taskElement, 'BaselineStart'));
    final baselineFinish = _parseDateTime(_getText(taskElement, 'BaselineFinish'));

    final work = _parseDuration(_getText(taskElement, 'Work'));

    final percentComplete = _getInt(taskElement, 'PercentComplete');
    final percentWorkComplete = _getInt(taskElement, 'PercentWorkComplete');

    final constraintType = _parseTaskConstraint(_getText(taskElement, 'ConstraintType'));
    final constraintDate = _parseDateTime(_getText(taskElement, 'ConstraintDate'));

    final type = _parseTaskType(_getText(taskElement, 'Type'));

    final isMilestone = _getBool(taskElement, 'Milestone') ?? false;
    final isSummary = _getBool(taskElement, 'Summary') ?? false;
    final isCritical = _getBool(taskElement, 'Critical') ?? false;

    final notes = _getText(taskElement, 'Notes');
    final priority = _getInt(taskElement, 'Priority');

    final cost = _parseCurrency(_getText(taskElement, 'Cost'));
    final baselineCost = _parseCurrency(_getText(taskElement, 'BaselineCost'));
    final actualCost = _parseCurrency(_getText(taskElement, 'ActualCost'));

    final actualStart = _parseDateTime(_getText(taskElement, 'ActualStart'));
    final actualFinish = _parseDateTime(_getText(taskElement, 'ActualFinish'));

    final outlineLevel = _getInt(taskElement, 'OutlineLevel');
    final outlineNumber = _getText(taskElement, 'OutlineNumber');

    // Predecessors - each PredecessorLink is a direct child of the task element
    final predecessorLinkElements = _findAllChildElements(taskElement, 'PredecessorLink');
    final predecessors = _parsePredecessors(predecessorLinkElements);

    print('DEBUG: Created task: ${name}, ID: task_$uid');

    return Task(
      id: 'task_$uid',
      projectId: projectId,
      name: name,
      wbs: wbs,
      wbsString: wbsString,
      startDate: startDate,
      finishDate: finishDate,
      baselineStartDate: baselineStart,
      baselineFinishDate: baselineFinish,
      durationDays: _parseDurationToDays(_getText(taskElement, 'Duration')),
      work: work,
      percentComplete: percentComplete,
      percentWorkComplete: percentWorkComplete,
      constraintType: constraintType,
      constraintDate: constraintDate,
      type: type,
      isMilestone: isMilestone,
      isSummary: isSummary,
      isCritical: isCritical,
      notes: notes,
      predecessorIds: predecessors.isEmpty ? null : predecessors.join(','),
      priority: priority,
      cost: cost,
      baselineCost: baselineCost,
      actualCost: actualCost,
      actualStartDate: actualStart,
      actualFinishDate: actualFinish,
      outlineLevel: outlineLevel,
      outlineNumber: outlineNumber,
    );
  }

  /// Parse all resources from the Project element
  static List<Resource> _parseResources(XmlElement projectElement, String projectId) {
    final resourcesElement = _findChildElement(projectElement, 'Resources');
    if (resourcesElement == null) return [];

    final resourceElements = _findAllChildElements(resourcesElement, 'Resource');
    final resources = <Resource>[];

    for (final resourceElement in resourceElements) {
      try {
        final uid = _getInt(resourceElement, 'UID');
        if (uid == 0) continue; // UID=0 is the MS Project "unassigned" placeholder
        final resource = _parseResource(resourceElement, projectId);
        resources.add(resource);
      } catch (e) {
        // Skip invalid resources
        continue;
      }
    }

    return resources;
  }

  /// Parse a single Resource element
  static Resource _parseResource(XmlElement resourceElement, String projectId) {
    final uid = _getInt(resourceElement, 'UID');
    final name = _getText(resourceElement, 'Name') ?? 'Unnamed Resource';

    final type = _parseResourceType(_getText(resourceElement, 'Type'));

    final initials = _getText(resourceElement, 'Initials');
    final group = _getText(resourceElement, 'Group');
    final email = _getText(resourceElement, 'EmailAddress');
    final phone = _getText(resourceElement, 'Phone');

    final maxUnits = _getInt(resourceElement, 'MaxUnits');
    final peakUnits = _getDouble(resourceElement, 'PeakUnits');

    final isEnterprise = _getBool(resourceElement, 'IsEnterprise') ?? false;
    final isGeneric = _getBool(resourceElement, 'IsGeneric') ?? false;

    final standardRate = _parseCurrency(_getText(resourceElement, 'StandardRate'));
    final overtimeRate = _parseCurrency(_getText(resourceElement, 'OvertimeRate'));
    final costPerUse = _parseCurrency(_getText(resourceElement, 'CostPerUse'));

    final work = _parseDuration(_getText(resourceElement, 'Work'));
    final actualWork = _parseDuration(_getText(resourceElement, 'ActualWork'));
    final remainingWork = _parseDuration(_getText(resourceElement, 'RemainingWork'));

    final percentWorkComplete = _getDouble(resourceElement, 'PercentWorkComplete');

    final availableFrom = _parseDateTime(_getText(resourceElement, 'AvailableFrom'));
    final availableTo = _parseDateTime(_getText(resourceElement, 'AvailableTo'));

    final notes = _getText(resourceElement, 'Notes');
    final code = _getText(resourceElement, 'Code');

    return Resource(
      id: 'res_$uid',
      projectId: projectId,
      name: name,
      type: type,
      initials: initials,
      group: group,
      email: email,
      phone: phone,
      maxUnits: maxUnits,
      peakUnits: peakUnits,
      isEnterprise: isEnterprise,
      isGeneric: isGeneric,
      standardRate: standardRate,
      overtimeRate: overtimeRate,
      costPerUse: costPerUse,
      work: work,
      actualWork: actualWork,
      remainingWork: remainingWork,
      percentWorkComplete: percentWorkComplete,
      availableFrom: availableFrom,
      availableTo: availableTo,
      notes: notes,
      code: code,
    );
  }

  /// Parse all assignments from the Project element
  static List<Assignment> _parseAssignments(
    XmlElement projectElement,
    List<Task> tasks,
    List<Resource> resources,
  ) {
    final assignmentsElement = _findChildElement(projectElement, 'Assignments');
    if (assignmentsElement == null) return [];

    final assignmentElements = _findAllChildElements(assignmentsElement, 'Assignment');
    final assignments = <Assignment>[];

    // Create maps for easy lookup: UID → internal id
    // Task id is 'task_$uid', so extract UID by stripping prefix
    final taskMap = {
      for (var t in tasks)
        int.tryParse(t.id.replaceFirst('task_', '')) ?? -1: t.id
    };
    final resourceMap = {
      for (var r in resources)
        int.tryParse(r.id.replaceFirst('res_', '')) ?? -1: r.id
    };

    for (final assignmentElement in assignmentElements) {
      try {
        final taskUid = _getInt(assignmentElement, 'TaskUID');
        final resourceUid = _getInt(assignmentElement, 'ResourceUID');

        final taskId = taskMap[taskUid];
        final resourceId = resourceMap[resourceUid];

        if (taskId == null || resourceId == null) continue;

        final assignment = _parseAssignment(assignmentElement, taskId, resourceId);
        assignments.add(assignment);

        // Back-fill task.resourceId from the first assignment for this task
        final task = tasks.where((t) => t.id == taskId).firstOrNull;
        task?.resourceId ??= resourceId;
      } catch (e) {
        // Skip invalid assignments
        continue;
      }
    }

    return assignments;
  }

  /// Parse a single Assignment element
  static Assignment _parseAssignment(XmlElement assignmentElement, String taskId, String resourceId) {
    final uid = _getInt(assignmentElement, 'UID');

    final units = _getInt(assignmentElement, 'Units');
    final work = _parseDuration(_getText(assignmentElement, 'Work'));
    final regularWork = _parseDuration(_getText(assignmentElement, 'RegularWork'));
    final overtimeWork = _parseDuration(_getText(assignmentElement, 'OvertimeWork'));

    final start = _parseDateTime(_getText(assignmentElement, 'Start'));
    final finish = _parseDateTime(_getText(assignmentElement, 'Finish'));
    final actualStart = _parseDateTime(_getText(assignmentElement, 'ActualStart'));
    final actualFinish = _parseDateTime(_getText(assignmentElement, 'ActualFinish'));

    final cost = _parseCurrency(_getText(assignmentElement, 'Cost'));
    final actualCost = _parseCurrency(_getText(assignmentElement, 'ActualCost'));
    final remainingCost = _parseCurrency(_getText(assignmentElement, 'RemainingCost'));
    final remainingWork = _parseDuration(_getText(assignmentElement, 'RemainingWork'));

    final percentWorkComplete = _getInt(assignmentElement, 'PercentWorkComplete');
    final peakUnits = _getDouble(assignmentElement, 'PeakUnits');

    final baselineWork = _parseDuration(_getText(assignmentElement, 'BaselineWork'));
    final baselineCost = _parseCurrency(_getText(assignmentElement, 'BaselineCost'));
    final baselineStart = _parseDateTime(_getText(assignmentElement, 'BaselineStart'));
    final baselineFinish = _parseDateTime(_getText(assignmentElement, 'BaselineFinish'));

    return Assignment(
      id: 'assign_$uid',
      taskId: taskId,
      resourceId: resourceId,
      units: units,
      work: work,
      regularWork: regularWork,
      overtimeWork: overtimeWork,
      start: start,
      finish: finish,
      actualStart: actualStart,
      actualFinish: actualFinish,
      cost: cost,
      actualCost: actualCost,
      remainingCost: remainingCost,
      remainingWork: remainingWork,
      percentWorkComplete: percentWorkComplete,
      peakUnits: peakUnits,
      baselineWork: baselineWork,
      baselineCost: baselineCost,
      baselineStart: baselineStart?.millisecondsSinceEpoch,
      baselineFinish: baselineFinish?.millisecondsSinceEpoch,
    );
  }

  /// Parse predecessor links into task IDs
  static List<String> _parsePredecessors(List<XmlElement> predecessorLinkElements) {
    final predecessors = <String>[];
    for (final link in predecessorLinkElements) {
      final uid = _getInt(link, 'PredecessorUID');
      if (uid != null) {
        predecessors.add('task_$uid');
      }
    }
    return predecessors;
  }

  // Helper methods for XML parsing

  static String? _getText(XmlElement element, String tagName) {
    final child = _findChildElement(element, tagName);
    return child?.innerText.trim();
  }

  static XmlElement? _findChildElement(XmlElement element, String tagName) {
    // Try direct match (no namespace)
    var result = element.findElements(tagName).firstOrNull;
    if (result != null) return result;

    // Try MS Project namespace
    result = element.findElements(tagName, namespace: _namespace).firstOrNull;
    if (result != null) return result;

    // Fall back to iterating through child elements
    for (final child in element.childElements) {
      if (child.localName == tagName) {
        return child;
      }
    }

    return null;
  }

  static List<XmlElement> _findAllChildElements(XmlElement element, String tagName) {
    // Try MS Project namespace first
    final nsResults = element.findElements(tagName, namespace: _namespace).toList();
    if (nsResults.isNotEmpty) return nsResults;

    // Try without namespace
    final noNsResults = element.findElements(tagName).toList();
    if (noNsResults.isNotEmpty) return noNsResults;

    // Fall back to local name match
    return element.childElements
        .where((child) => child.localName == tagName)
        .toList();
  }

  static int? _getInt(XmlElement element, String tagName) {
    final text = _getText(element, tagName);
    if (text == null) return null;
    return int.tryParse(text);
  }

  static double? _getDouble(XmlElement element, String tagName) {
    final text = _getText(element, tagName);
    if (text == null) return null;
    return double.tryParse(text);
  }

  static bool? _getBool(XmlElement element, String tagName) {
    final text = _getText(element, tagName);
    if (text == null) return null;
    return text.toLowerCase() == 'true' || text == '1';
  }

  static DateTime? _parseDateTime(String? text) {
    if (text == null || text.isEmpty) return null;
    try {
      return DateTime.parse(text);
    } catch (e) {
      return null;
    }
  }

  /// Parse duration in MS Project format (e.g., "PT8H0M0S" for 8 hours)
  /// Returns duration in minutes
  static int _parseDuration(String? text) {
    if (text == null || text.isEmpty) return 0;

    // ISO 8601 duration format: PT[n]H[n]M[n]S
    if (text.startsWith('PT')) {
      int hours = 0;
      int minutes = 0;

      final hoursMatch = RegExp(r'(\d+)H').firstMatch(text);
      final minutesMatch = RegExp(r'(\d+)M').firstMatch(text);

      if (hoursMatch != null) {
        hours = int.parse(hoursMatch.group(1)!);
      }
      if (minutesMatch != null) {
        minutes = int.parse(minutesMatch.group(1)!);
      }

      return (hours * 60) + minutes;
    }

    // Try parsing as plain number (minutes)
    return int.tryParse(text) ?? 0;
  }

  /// Parse currency value (in cents) from MS Project format
  static int? _parseCurrency(String? text) {
    if (text == null || text.isEmpty) return null;
    final value = double.tryParse(text);
    if (value == null) return null;
    return (value * 100).round(); // Convert to cents
  }

  static TaskConstraint _parseTaskConstraint(String? text) {
    switch (text?.toLowerCase()) {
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

  static TaskType _parseTaskType(String? text) {
    switch (text?.toLowerCase()) {
      case 'fixedwork':
        return TaskType.fixedWork;
      case 'fixedduration':
        return TaskType.fixedDuration;
      default:
        return TaskType.fixedUnits;
    }
  }

  static ResourceType _parseResourceType(String? text) {
    // MS Project resource types: 0 = Work, 1 = Material, 2 = Cost
    // Work and Material resources are both assignable people/items (member).
    // Only Cost resources are non-assignable (backup).
    switch (text) {
      case '2':
        return ResourceType.backup;
      default:
        return ResourceType.member;
    }
  }

  /// Parse Microsoft Project binary (.mpp) file
  /// Note: This is a stub implementation. Full .mpp parsing requires
  /// understanding the proprietary binary format or using a third-party library.
  static Future<Project> parseMppFile(String filePath) async {
    throw UnimplementedError(
      '.mpp binary format parsing is not implemented. '
      'Please use .xml format files or convert your .mpp files to XML format.',
    );
  }

  /// Parses ISO 8601 duration string to whole calendar days.
  static int _parseDurationToDays(String? duration) {
    if (duration == null || duration.isEmpty) return 1;
    final dayMatch = RegExp(r'P(\d+)D').firstMatch(duration);
    if (dayMatch != null) return int.parse(dayMatch.group(1)!);
    final hourMatch = RegExp(r'PT(\d+)H').firstMatch(duration);
    if (hourMatch != null) {
      final hours = int.parse(hourMatch.group(1)!);
      return (hours / 8).round().clamp(1, 9999);
    }
    return 1;
  }

  /// Parses <Calendars> into a map of calendarUID → non-working dates.
  static Map<int, List<DateTime>> _parseCalendarExceptions(XmlElement root) {
    final result = <int, List<DateTime>>{};
    final calendarsEl = _findChildElement(root, 'Calendars');
    if (calendarsEl == null) return result;

    for (final cal in _findAllChildElements(calendarsEl, 'Calendar')) {
      final uid = _getInt(cal, 'UID');
      if (uid == null) continue;
      final exceptionsEl = _findChildElement(cal, 'Exceptions');
      if (exceptionsEl == null) continue;

      final dates = <DateTime>[];
      for (final exc in _findAllChildElements(exceptionsEl, 'Exception')) {
        final working = _getInt(exc, 'DayWorking') ?? 1;
        if (working != 0) continue;
        final period = _findChildElement(exc, 'TimePeriod');
        if (period == null) continue;
        final fromText = _getText(period, 'FromDate');
        final toText = _getText(period, 'ToDate');
        if (fromText == null) continue;
        DateTime from;
        try { from = DateTime.parse(fromText); } catch (_) { continue; }
        DateTime? to;
        try { to = toText != null ? DateTime.parse(toText) : null; } catch (_) {}
        var current = DateTime(from.year, from.month, from.day);
        final endDate = to != null ? DateTime(to.year, to.month, to.day) : current;
        while (!current.isAfter(endDate)) {
          dates.add(current);
          current = current.add(const Duration(days: 1));
        }
      }
      result[uid] = dates;
    }
    return result;
  }

  /// Validate if a file is a valid Microsoft Project file
  static bool isValidMsProjectFile(String filePath) {
    final file = File(filePath);
    if (!file.existsSync()) return false;

    final extension = filePath.toLowerCase().split('.').last;
    return extension == 'xml' || extension == 'mpp';
  }

  /// Get the file type (xml or mpp)
  static String getFileType(String filePath) {
    final extension = filePath.toLowerCase().split('.').last;
    return extension;
  }
}
