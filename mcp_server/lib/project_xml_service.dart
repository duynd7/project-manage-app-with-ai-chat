import 'dart:io';
import 'package:xml/xml.dart';

/// Reads and writes MS Project XML files at the DOM level.
class ProjectXmlService {
  static const _ns = 'http://schemas.microsoft.com/project';

  // ── Reading ───────────────────────────────────────────────────────────────

  /// Parses a project XML file and returns structured data.
  static Map<String, dynamic> readProject(String filePath) {
    final file = File(filePath);
    if (!file.existsSync()) {
      throw FileSystemException('File not found', filePath);
    }
    final doc = XmlDocument.parse(file.readAsStringSync());
    final root = doc.rootElement;

    final resources = _readResources(root);
    final assignments = _readAssignments(root);
    final resourceNameByUid = <int, String>{
      for (final r in resources) r['uid'] as int: r['name'] as String,
    };

    return {
      'filePath': filePath,
      'project': _readProjectMeta(root),
      'tasks': _readTasks(root, assignments, resourceNameByUid),
      'resources': resources,
      'assignments': assignments,
    };
  }

  /// Builds a map of taskUid → list of resourceUids from the <Assignments> section.
  static Map<int, List<int>> _readAssignments(XmlElement root) {
    final el = _child(root, 'Assignments');
    if (el == null) return {};
    final map = <int, List<int>>{};
    for (final a in _children(el, 'Assignment')) {
      final taskUid = _int(a, 'TaskUID');
      final resUid = _int(a, 'ResourceUID');
      if (taskUid == null || resUid == null) continue;
      if (resUid == 0) continue; // skip placeholder
      map.putIfAbsent(taskUid, () => []).add(resUid);
    }
    return map;
  }

  static Map<String, dynamic> _readProjectMeta(XmlElement root) {
    return {
      'name': _text(root, 'Name') ?? 'Untitled',
      'startDate': _text(root, 'StartDate'),
      'finishDate': _text(root, 'FinishDate'),
      'author': _text(root, 'Author'),
      'company': _text(root, 'Company'),
      'statusDate': _text(root, 'StatusDate'),
    };
  }

  static List<Map<String, dynamic>> _readTasks(
    XmlElement root,
    Map<int, List<int>> assignments,
    Map<int, String> resourceNameByUid,
  ) {
    final tasksEl = _child(root, 'Tasks');
    if (tasksEl == null) return [];

    return _children(tasksEl, 'Task').map((el) {
      final uid = _int(el, 'UID');
      final resUids = (uid != null ? assignments[uid] : null) ?? const <int>[];
      final resNames = resUids
          .map((r) => resourceNameByUid[r])
          .whereType<String>()
          .toList();
      return <String, dynamic>{
        'uid': uid,
        'name': _text(el, 'Name') ?? '',
        'wbs': _text(el, 'WBS'),
        'outlineLevel': _int(el, 'OutlineLevel'),
        'start': _text(el, 'Start'),
        'finish': _text(el, 'Finish'),
        'duration': _text(el, 'Duration'),
        'percentComplete': _int(el, 'PercentComplete'),
        'isMilestone': _bool(el, 'Milestone'),
        'isSummary': _bool(el, 'Summary'),
        'isCritical': _bool(el, 'Critical'),
        'notes': _text(el, 'Notes'),
        'priority': _int(el, 'Priority'),
        'predecessors': _children(el, 'PredecessorLink')
            .map((p) => _int(p, 'PredecessorUID'))
            .where((u) => u != null)
            .toList(),
        'resourceUids': resUids,
        'resourceNames': resNames,
      };
    }).toList();
  }

  static List<Map<String, dynamic>> _readResources(XmlElement root) {
    final resourcesEl = _child(root, 'Resources');
    if (resourcesEl == null) return [];

    return _children(resourcesEl, 'Resource')
        .where((el) => (_int(el, 'UID') ?? 0) != 0) // skip UID=0 placeholder
        .map((el) {
      return <String, dynamic>{
        'uid': _int(el, 'UID'),
        'name': _text(el, 'Name') ?? '',
        'type': _int(el, 'Type'),
        'email': _text(el, 'EmailAddress'),
        'group': _text(el, 'Group'),
        'maxUnits': _int(el, 'MaxUnits'),
        'calendarUid': _int(el, 'CalendarUID'),
      };
    }).toList();
  }

  // ── Writing ───────────────────────────────────────────────────────────────

  /// Updates fields on a task identified by UID. Returns the updated task data.
  static Map<String, dynamic> updateTask(
      String filePath, int uid, Map<String, dynamic> fields) {
    final file = File(filePath);
    final doc = XmlDocument.parse(file.readAsStringSync());
    final root = doc.rootElement;

    final tasksEl = _child(root, 'Tasks');
    if (tasksEl == null) throw StateError('No <Tasks> element in file');

    final taskEl = _children(tasksEl, 'Task')
        .where((el) => _int(el, 'UID') == uid)
        .firstOrNull;
    if (taskEl == null) throw ArgumentError('Task UID $uid not found');

    _applyTaskFields(taskEl, fields);

    file.writeAsStringSync(doc.toXmlString(pretty: true, indent: '    '));
    return _taskToMap(taskEl);
  }

  /// Updates multiple tasks in one XML read/write cycle.
  /// `updates` is a list of {uid, ...fields} maps. Returns a list of
  /// {uid, updated, error?} results in the same order.
  static List<Map<String, dynamic>> bulkUpdateTasks(
      String filePath, List<Map<String, dynamic>> updates) {
    final file = File(filePath);
    final doc = XmlDocument.parse(file.readAsStringSync());
    final root = doc.rootElement;

    final tasksEl = _child(root, 'Tasks');
    if (tasksEl == null) throw StateError('No <Tasks> element in file');

    // Index tasks by UID once.
    final taskByUid = <int, XmlElement>{
      for (final el in _children(tasksEl, 'Task'))
        if (_int(el, 'UID') != null) _int(el, 'UID')!: el,
    };

    final results = <Map<String, dynamic>>[];
    var anyChanged = false;
    for (final update in updates) {
      final uid = update['uid'];
      if (uid is! int) {
        results.add({'uid': uid, 'updated': false, 'error': 'uid is required'});
        continue;
      }
      final taskEl = taskByUid[uid];
      if (taskEl == null) {
        results.add({'uid': uid, 'updated': false, 'error': 'Task not found'});
        continue;
      }
      final fields = Map<String, dynamic>.from(update)..remove('uid');
      _applyTaskFields(taskEl, fields);
      results.add({'uid': uid, 'updated': true, 'task': _taskToMap(taskEl)});
      anyChanged = true;
    }

    if (anyChanged) {
      file.writeAsStringSync(doc.toXmlString(pretty: true, indent: '    '));
    }
    return results;
  }

  /// Adds a new task to the project. Returns the new task data with assigned UID.
  static Map<String, dynamic> addTask(
      String filePath, Map<String, dynamic> fields) {
    final file = File(filePath);
    final doc = XmlDocument.parse(file.readAsStringSync());
    final root = doc.rootElement;

    var tasksEl = _child(root, 'Tasks');
    if (tasksEl == null) {
      tasksEl = XmlElement(XmlName('Tasks'));
      root.children.add(tasksEl);
    }

    // Find next UID
    final existingUids = _children(tasksEl, 'Task')
        .map((el) => _int(el, 'UID') ?? 0)
        .toList();
    final nextUid = existingUids.isEmpty ? 1 : existingUids.reduce((a, b) => a > b ? a : b) + 1;

    final ns = root.name.namespaceUri;
    final taskEl = XmlElement(
      ns != null && ns.isNotEmpty ? XmlName('Task', null) : XmlName('Task'),
    );

    _setChildText(taskEl, 'UID', '$nextUid', ns);
    _setChildText(taskEl, 'Name', (fields['name'] as String?) ?? 'New Task', ns);

    // Apply remaining fields
    _applyTaskFields(taskEl, fields, ns: ns);

    tasksEl.children.add(taskEl);
    file.writeAsStringSync(doc.toXmlString(pretty: true, indent: '    '));
    return _taskToMap(taskEl);
  }

  /// Deletes a task by UID. Returns true if deleted.
  static bool deleteTask(String filePath, int uid) {
    final file = File(filePath);
    final doc = XmlDocument.parse(file.readAsStringSync());
    final root = doc.rootElement;

    final tasksEl = _child(root, 'Tasks');
    if (tasksEl == null) return false;

    final taskEl = _children(tasksEl, 'Task')
        .where((el) => _int(el, 'UID') == uid)
        .firstOrNull;
    if (taskEl == null) return false;

    tasksEl.children.remove(taskEl);
    file.writeAsStringSync(doc.toXmlString(pretty: true, indent: '    '));
    return true;
  }

  /// Assigns a resource to a task by adding an <Assignment> element.
  /// Returns the new assignment data.
  static Map<String, dynamic> assignTask(
      String filePath, int taskUid, int resourceUid) {
    final file = File(filePath);
    final doc = XmlDocument.parse(file.readAsStringSync());
    final root = doc.rootElement;
    final ns = root.name.namespaceUri;

    var assignmentsEl = _child(root, 'Assignments');
    if (assignmentsEl == null) {
      assignmentsEl = XmlElement(XmlName('Assignments'));
      root.children.add(assignmentsEl);
    }

    // Find next assignment UID
    final existingUids = _children(assignmentsEl, 'Assignment')
        .map((el) => _int(el, 'UID') ?? 0)
        .toList();
    final nextUid =
        existingUids.isEmpty ? 1 : existingUids.reduce((a, b) => a > b ? a : b) + 1;

    final assignEl = XmlElement(XmlName('Assignment'));
    _setChildText(assignEl, 'UID', '$nextUid', ns);
    _setChildText(assignEl, 'TaskUID', '$taskUid', ns);
    _setChildText(assignEl, 'ResourceUID', '$resourceUid', ns);

    // Copy start/finish from the task if available
    final tasksEl = _child(root, 'Tasks');
    if (tasksEl != null) {
      final taskEl = _children(tasksEl, 'Task')
          .where((el) => _int(el, 'UID') == taskUid)
          .firstOrNull;
      if (taskEl != null) {
        final start = _text(taskEl, 'Start');
        final finish = _text(taskEl, 'Finish');
        final work = _text(taskEl, 'Work') ?? _text(taskEl, 'Duration');
        if (start != null) _setChildText(assignEl, 'Start', start, ns);
        if (finish != null) _setChildText(assignEl, 'Finish', finish, ns);
        if (work != null) _setChildText(assignEl, 'Work', work, ns);
      }
    }

    assignmentsEl.children.add(assignEl);
    file.writeAsStringSync(doc.toXmlString(pretty: true, indent: '    '));

    return {
      'uid': nextUid,
      'taskUid': taskUid,
      'resourceUid': resourceUid,
    };
  }

  // ── Field application ─────────────────────────────────────────────────────

  static void _applyTaskFields(XmlElement el, Map<String, dynamic> fields,
      {String? ns}) {
    final nsUri = ns ?? el.name.namespaceUri;
    final fieldMap = <String, String>{
      'name': 'Name',
      'start': 'Start',
      'finish': 'Finish',
      'duration': 'Duration',
      'percentComplete': 'PercentComplete',
      'notes': 'Notes',
      'priority': 'Priority',
      'isMilestone': 'Milestone',
      'isSummary': 'Summary',
      'isCritical': 'Critical',
      'outlineLevel': 'OutlineLevel',
      'wbs': 'WBS',
    };

    for (final entry in fieldMap.entries) {
      if (fields.containsKey(entry.key)) {
        final value = fields[entry.key];
        if (value == null) continue;
        final strVal = value is bool ? (value ? '1' : '0') : '$value';
        _setChildText(el, entry.value, strVal, nsUri);
      }
    }
  }

  static Map<String, dynamic> _taskToMap(XmlElement el) {
    return {
      'uid': _int(el, 'UID'),
      'name': _text(el, 'Name') ?? '',
      'wbs': _text(el, 'WBS'),
      'outlineLevel': _int(el, 'OutlineLevel'),
      'start': _text(el, 'Start'),
      'finish': _text(el, 'Finish'),
      'duration': _text(el, 'Duration'),
      'percentComplete': _int(el, 'PercentComplete'),
      'isMilestone': _bool(el, 'Milestone'),
      'isSummary': _bool(el, 'Summary'),
      'isCritical': _bool(el, 'Critical'),
      'notes': _text(el, 'Notes'),
      'priority': _int(el, 'Priority'),
    };
  }

  // ── Calendars & days-off ──────────────────────────────────────────────────

  /// Reads calendars. Returns list of {uid, name, baseCalendarUid, exceptions: [...]}.
  /// Each exception: {name, fromDate, toDate, dayWorking}.
  static List<Map<String, dynamic>> readCalendars(String filePath) {
    final file = File(filePath);
    final doc = XmlDocument.parse(file.readAsStringSync());
    final calendarsEl = _child(doc.rootElement, 'Calendars');
    if (calendarsEl == null) return [];
    return _children(calendarsEl, 'Calendar')
        .map((el) => _calendarToMap(el))
        .toList();
  }

  static Map<String, dynamic> _calendarToMap(XmlElement el) {
    final exceptions = <Map<String, dynamic>>[];
    final exEl = _child(el, 'Exceptions');
    if (exEl != null) {
      for (final e in _children(exEl, 'Exception')) {
        final tp = _child(e, 'TimePeriod');
        exceptions.add({
          'name': _text(e, 'Name'),
          'fromDate': tp != null ? _text(tp, 'FromDate') : null,
          'toDate': tp != null ? _text(tp, 'ToDate') : null,
          'dayWorking': _int(e, 'DayWorking'),
        });
      }
    }
    return {
      'uid': _int(el, 'UID'),
      'name': _text(el, 'Name'),
      'isBaseCalendar': _bool(el, 'IsBaseCalendar'),
      'baseCalendarUid': _int(el, 'BaseCalendarUID'),
      'exceptions': exceptions,
    };
  }

  /// Finds the calendar element for a resource (by name) or the project
  /// base calendar (when resourceName is null).
  static XmlElement? _findCalendarElement(
      XmlElement root, String? resourceName) {
    final calendarsEl = _child(root, 'Calendars');
    if (calendarsEl == null) return null;
    final calendars = _children(calendarsEl, 'Calendar').toList();
    if (resourceName == null) {
      // Project base calendar: referenced by root <CalendarUID>
      final projCalUid = _int(root, 'CalendarUID');
      if (projCalUid == null) {
        return calendars.firstWhere(
          (c) => _bool(c, 'IsBaseCalendar'),
          orElse: () => calendars.first,
        );
      }
      return calendars
          .where((c) => _int(c, 'UID') == projCalUid)
          .firstOrNull;
    }
    // Resource calendar: find resource → calendarUid → calendar element
    final resourcesEl = _child(root, 'Resources');
    if (resourcesEl == null) return null;
    final resEl = _children(resourcesEl, 'Resource')
        .where((r) =>
            (_text(r, 'Name') ?? '').toLowerCase() == resourceName.toLowerCase())
        .firstOrNull;
    if (resEl == null) {
      throw ArgumentError('Resource not found: $resourceName');
    }
    final calUid = _int(resEl, 'CalendarUID');
    if (calUid == null) return null;
    return calendars.where((c) => _int(c, 'UID') == calUid).firstOrNull;
  }

  /// Lists days off (holidays project-wide + personal leave) overlapping
  /// the optional date range. If resourceName is given, only that person's
  /// leave is returned.
  static List<Map<String, dynamic>> listDaysOff(
    String filePath, {
    DateTime? from,
    DateTime? to,
    String? resourceName,
  }) {
    final file = File(filePath);
    final doc = XmlDocument.parse(file.readAsStringSync());
    final root = doc.rootElement;

    final calendarsEl = _child(root, 'Calendars');
    if (calendarsEl == null) return [];

    // Build resource calendar → name map
    final resCalToName = <int, String>{};
    final resourcesEl = _child(root, 'Resources');
    if (resourcesEl != null) {
      for (final r in _children(resourcesEl, 'Resource')) {
        final calUid = _int(r, 'CalendarUID');
        final name = _text(r, 'Name');
        if (calUid != null && name != null) {
          resCalToName[calUid] = name;
        }
      }
    }

    final results = <Map<String, dynamic>>[];
    for (final c in _children(calendarsEl, 'Calendar')) {
      final calUid = _int(c, 'UID');
      final isBase = _bool(c, 'IsBaseCalendar');
      final owner = isBase ? null : (calUid != null ? resCalToName[calUid] : null);

      if (resourceName != null) {
        if (owner == null ||
            owner.toLowerCase() != resourceName.toLowerCase()) {
          continue;
        }
      }

      final exEl = _child(c, 'Exceptions');
      if (exEl == null) continue;
      for (final e in _children(exEl, 'Exception')) {
        if (_int(e, 'DayWorking') != 0) continue; // only non-working
        final tp = _child(e, 'TimePeriod');
        if (tp == null) continue;
        final fromStr = _text(tp, 'FromDate');
        final toStr = _text(tp, 'ToDate');
        if (fromStr == null || toStr == null) continue;
        final fDate = DateTime.tryParse(fromStr);
        final tDate = DateTime.tryParse(toStr);
        if (fDate == null || tDate == null) continue;
        if (from != null && tDate.isBefore(from)) continue;
        if (to != null && fDate.isAfter(to)) continue;
        results.add({
          'owner': owner, // null = project holiday
          'calendarUid': calUid,
          'name': _text(e, 'Name') ?? '',
          'fromDate': fromStr,
          'toDate': toStr,
        });
      }
    }
    results.sort((a, b) =>
        (a['fromDate'] as String).compareTo(b['fromDate'] as String));
    return results;
  }

  /// Adds a day-off exception. If resourceName is given, adds to that
  /// resource's calendar; otherwise adds a project-wide holiday to the
  /// project base calendar.
  static Map<String, dynamic> addDaysOff(
    String filePath, {
    required DateTime fromDate,
    required DateTime toDate,
    required String name,
    String? resourceName,
  }) {
    final file = File(filePath);
    final doc = XmlDocument.parse(file.readAsStringSync());
    final root = doc.rootElement;
    final ns = root.name.namespaceUri;

    final calEl = _findCalendarElement(root, resourceName);
    if (calEl == null) {
      throw StateError(
          'Calendar not found for ${resourceName ?? "project"}');
    }

    var exceptionsEl = _child(calEl, 'Exceptions');
    if (exceptionsEl == null) {
      exceptionsEl = XmlElement(XmlName('Exceptions'));
      calEl.children.add(exceptionsEl);
    }

    final from = _formatDateTime(fromDate, endOfDay: false);
    final to = _formatDateTime(toDate, endOfDay: true);

    final exEl = XmlElement(XmlName('Exception'));
    _setChildText(exEl, 'EnteredByOccurrences', '0', ns);
    final tp = XmlElement(XmlName('TimePeriod'));
    _setChildText(tp, 'FromDate', from, ns);
    _setChildText(tp, 'ToDate', to, ns);
    exEl.children.add(tp);
    _setChildText(exEl, 'Occurrences', '1', ns);
    _setChildText(exEl, 'Name', name, ns);
    _setChildText(exEl, 'Type', '1', ns);
    _setChildText(exEl, 'DayWorking', '0', ns);

    exceptionsEl.children.add(exEl);
    file.writeAsStringSync(doc.toXmlString(pretty: true, indent: '    '));

    return {
      'owner': resourceName,
      'name': name,
      'fromDate': from,
      'toDate': to,
    };
  }

  /// Removes day-off exceptions overlapping the given date range.
  /// If resourceName is given, only that person's calendar is touched.
  /// Returns the list of removed exceptions.
  static List<Map<String, dynamic>> removeDaysOff(
    String filePath, {
    required DateTime fromDate,
    required DateTime toDate,
    String? resourceName,
  }) {
    final file = File(filePath);
    final doc = XmlDocument.parse(file.readAsStringSync());
    final root = doc.rootElement;

    final calendarsEl = _child(root, 'Calendars');
    if (calendarsEl == null) return [];

    final resCalToName = <int, String>{};
    final resourcesEl = _child(root, 'Resources');
    if (resourcesEl != null) {
      for (final r in _children(resourcesEl, 'Resource')) {
        final calUid = _int(r, 'CalendarUID');
        final name = _text(r, 'Name');
        if (calUid != null && name != null) resCalToName[calUid] = name;
      }
    }

    final removed = <Map<String, dynamic>>[];
    for (final c in _children(calendarsEl, 'Calendar')) {
      final calUid = _int(c, 'UID');
      final isBase = _bool(c, 'IsBaseCalendar');
      final owner = isBase ? null : (calUid != null ? resCalToName[calUid] : null);

      if (resourceName != null) {
        if (owner == null ||
            owner.toLowerCase() != resourceName.toLowerCase()) {
          continue;
        }
      } else {
        // If no resource filter: only touch the project base calendar,
        // not every personal calendar.
        if (!isBase) continue;
      }

      final exEl = _child(c, 'Exceptions');
      if (exEl == null) continue;

      final toRemove = <XmlElement>[];
      for (final e in _children(exEl, 'Exception')) {
        if (_int(e, 'DayWorking') != 0) continue;
        final tp = _child(e, 'TimePeriod');
        if (tp == null) continue;
        final fromStr = _text(tp, 'FromDate');
        final toStr = _text(tp, 'ToDate');
        if (fromStr == null || toStr == null) continue;
        final fDate = DateTime.tryParse(fromStr);
        final tDate = DateTime.tryParse(toStr);
        if (fDate == null || tDate == null) continue;
        if (tDate.isBefore(fromDate)) continue;
        if (fDate.isAfter(toDate)) continue;
        toRemove.add(e);
        removed.add({
          'owner': owner,
          'name': _text(e, 'Name') ?? '',
          'fromDate': fromStr,
          'toDate': toStr,
        });
      }
      for (final e in toRemove) {
        exEl.children.remove(e);
      }
    }

    if (removed.isNotEmpty) {
      file.writeAsStringSync(doc.toXmlString(pretty: true, indent: '    '));
    }
    return removed;
  }

  /// Formats a DateTime as `YYYY-MM-DDTHH:MM:SS`. When endOfDay is true,
  /// normalizes to 23:59:00 (matches MS Project convention).
  static String _formatDateTime(DateTime dt, {required bool endOfDay}) {
    final d = endOfDay
        ? DateTime(dt.year, dt.month, dt.day, 23, 59)
        : DateTime(dt.year, dt.month, dt.day, 0, 0);
    String pad(int n) => n.toString().padLeft(2, '0');
    return '${d.year}-${pad(d.month)}-${pad(d.day)}T${pad(d.hour)}:${pad(d.minute)}:00';
  }

  // ── XML helpers ───────────────────────────────────────────────────────────

  static void _setChildText(
      XmlElement parent, String tag, String value, String? ns) {
    var child = _child(parent, tag);
    if (child != null) {
      child.children.clear();
      child.children.add(XmlText(value));
    } else {
      final newEl = ns != null && ns.isNotEmpty
          ? XmlElement(XmlName(tag), [], [XmlText(value)])
          : XmlElement(XmlName(tag), [], [XmlText(value)]);
      parent.children.add(newEl);
    }
  }

  static String? _text(XmlElement el, String tag) {
    final child = _child(el, tag);
    return child?.innerText.trim();
  }

  static int? _int(XmlElement el, String tag) {
    final t = _text(el, tag);
    return t != null ? int.tryParse(t) : null;
  }

  static bool _bool(XmlElement el, String tag) {
    final t = _text(el, tag);
    return t == '1' || t?.toLowerCase() == 'true';
  }

  static XmlElement? _child(XmlElement el, String tag) {
    // Try namespace match first, then local name
    final nsResult = el.findElements(tag, namespace: _ns).firstOrNull;
    if (nsResult != null) return nsResult;
    final noNs = el.findElements(tag).firstOrNull;
    if (noNs != null) return noNs;
    return el.childElements
        .where((c) => c.localName == tag)
        .firstOrNull;
  }

  static List<XmlElement> _children(XmlElement el, String tag) {
    final nsResults = el.findElements(tag, namespace: _ns).toList();
    if (nsResults.isNotEmpty) return nsResults;
    final noNs = el.findElements(tag).toList();
    if (noNs.isNotEmpty) return noNs;
    return el.childElements.where((c) => c.localName == tag).toList();
  }
}
