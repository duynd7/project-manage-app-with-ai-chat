import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'project_xml_service.dart';

/// MCP stdio server implementing the 2024-11-05 protocol.
/// Reads JSON-RPC 2.0 messages from stdin, writes responses to stdout.
/// All logging goes to stderr to avoid protocol interference.
class McpStdioServer {
  static const _protocolVersion = '2024-11-05';
  static const _serverName = 'project-manage-mcp';
  static const _serverVersion = '1.0.0';

  Future<void> run() async {
    _log('MCP server starting...');

    final lines = stdin
        .transform(utf8.decoder)
        .transform(const LineSplitter());

    await for (final line in lines) {
      if (line.trim().isEmpty) continue;
      try {
        final request = jsonDecode(line) as Map<String, dynamic>;
        final response = _handleMessage(request);
        if (response != null) {
          _send(response);
        }
      } catch (e) {
        _log('Error processing message: $e');
        _send({
          'jsonrpc': '2.0',
          'id': null,
          'error': {'code': -32700, 'message': 'Parse error: $e'},
        });
      }
    }
  }

  Map<String, dynamic>? _handleMessage(Map<String, dynamic> msg) {
    final method = msg['method'] as String?;
    final id = msg['id']; // null for notifications
    final params = msg['params'] as Map<String, dynamic>? ?? {};

    _log('← $method (id=$id)');

    // Notifications (no id) don't get responses
    if (id == null) {
      _handleNotification(method ?? '', params);
      return null;
    }

    try {
      final result = _dispatch(method ?? '', params);
      return {'jsonrpc': '2.0', 'id': id, 'result': result};
    } catch (e) {
      return {
        'jsonrpc': '2.0',
        'id': id,
        'error': {'code': -32603, 'message': '$e'},
      };
    }
  }

  void _handleNotification(String method, Map<String, dynamic> params) {
    switch (method) {
      case 'notifications/initialized':
        _log('Client initialized');
        break;
      case 'notifications/cancelled':
        _log('Request cancelled: ${params['requestId']}');
        break;
      default:
        _log('Unknown notification: $method');
    }
  }

  Map<String, dynamic> _dispatch(String method, Map<String, dynamic> params) {
    switch (method) {
      case 'initialize':
        return _initialize(params);
      case 'tools/list':
        return _toolsList();
      case 'tools/call':
        return _toolsCall(params);
      case 'ping':
        return {};
      default:
        throw _McpError(-32601, 'Method not found: $method');
    }
  }

  // ── Protocol methods ──────────────────────────────────────────────────────

  Map<String, dynamic> _initialize(Map<String, dynamic> params) {
    final clientInfo = params['clientInfo'] as Map<String, dynamic>? ?? {};
    _log('Client: ${clientInfo['name']} ${clientInfo['version']}');
    return {
      'protocolVersion': _protocolVersion,
      'capabilities': {
        'tools': {'listChanged': false},
      },
      'serverInfo': {
        'name': _serverName,
        'version': _serverVersion,
      },
    };
  }

  Map<String, dynamic> _toolsList() {
    return {
      'tools': [
        _toolDef(
          'read_project',
          'Read and parse an MS Project XML file. Returns project metadata, tasks, and resources.',
          {
            'type': 'object',
            'required': [],
            'properties': {
              'filePath': {
                'type': 'string',
                'description': 'Absolute path to the MS Project XML file',
              },
            },
          },
        ),
        _toolDef(
          'list_tasks',
          'List tasks in an MS Project XML file with rich filters. Supports filtering by date range, resource (uid or name), status (completed|inProgress|notStarted|overdue), criticality, milestones, summary rows, and name substring. Each returned task includes resourceUids and resourceNames. Use this one tool for most task queries (e.g. "tasks of TuanNL next week", "all milestones", "overdue tasks", "critical path items").',
          {
            'type': 'object',
            'required': [],
            'properties': {
              'filePath': {
                'type': 'string',
                'description': 'Absolute path to the MS Project XML file',
              },
              'startDate': {
                'type': 'string',
                'description': 'Filter start date (ISO 8601, e.g. 2026-03-24). Only tasks that finish on or after this date are included.',
              },
              'endDate': {
                'type': 'string',
                'description': 'Filter end date (ISO 8601, e.g. 2026-04-07). Only tasks that start on or before this date are included.',
              },
              'resourceUid': {
                'type': 'integer',
                'description': 'Only tasks assigned to this resource UID',
              },
              'resourceName': {
                'type': 'string',
                'description': 'Only tasks assigned to this resource (case-insensitive exact match, e.g. "TuanNL")',
              },
              'status': {
                'type': 'string',
                'description': 'Filter by status: completed | inProgress | notStarted | overdue (overdue uses "today" as reference)',
                'enum': ['completed', 'inProgress', 'notStarted', 'overdue'],
              },
              'onlyMilestones': {
                'type': 'boolean',
                'description': 'If true, return only milestone tasks',
              },
              'onlyCritical': {
                'type': 'boolean',
                'description': 'If true, return only critical-path tasks',
              },
              'excludeSummary': {
                'type': 'boolean',
                'description': 'If true, exclude summary (rollup) tasks. Default false.',
              },
              'nameContains': {
                'type': 'string',
                'description': 'Case-insensitive substring match on task name',
              },
            },
          },
        ),
        _toolDef(
          'list_resources',
          'List all resources (team members) in an MS Project XML file.',
          {
            'type': 'object',
            'required': [],
            'properties': {
              'filePath': {
                'type': 'string',
                'description': 'Absolute path to the MS Project XML file',
              },
            },
          },
        ),
        _toolDef(
          'get_task',
          'Get details of a specific task by its UID.',
          {
            'type': 'object',
            'required': ['uid'],
            'properties': {
              'filePath': {
                'type': 'string',
                'description': 'Absolute path to the MS Project XML file',
              },
              'uid': {
                'type': 'integer',
                'description': 'The task UID',
              },
            },
          },
        ),
        _toolDef(
          'update_task',
          'Update fields on an existing task. Writes changes back to the XML file.',
          {
            'type': 'object',
            'required': ['uid'],
            'properties': {
              'filePath': {
                'type': 'string',
                'description': 'Absolute path to the MS Project XML file',
              },
              'uid': {
                'type': 'integer',
                'description': 'The task UID to update',
              },
              'name': {'type': 'string', 'description': 'New task name'},
              'start': {
                'type': 'string',
                'description': 'Start date (ISO 8601, e.g. 2026-04-07T08:00:00)',
              },
              'finish': {
                'type': 'string',
                'description': 'Finish date (ISO 8601)',
              },
              'duration': {
                'type': 'string',
                'description': 'Duration in ISO 8601 (e.g. PT40H0M0S for 5 days)',
              },
              'percentComplete': {
                'type': 'integer',
                'description': 'Completion percentage (0-100)',
              },
              'notes': {'type': 'string', 'description': 'Task notes'},
              'priority': {'type': 'integer', 'description': 'Priority (0-1000)'},
              'isMilestone': {'type': 'boolean'},
              'isCritical': {'type': 'boolean'},
            },
          },
        ),
        _toolDef(
          'add_task',
          'Add a new task to the project XML file.',
          {
            'type': 'object',
            'required': ['name'],
            'properties': {
              'filePath': {
                'type': 'string',
                'description': 'Absolute path to the MS Project XML file',
              },
              'name': {'type': 'string', 'description': 'Task name'},
              'start': {'type': 'string', 'description': 'Start date (ISO 8601)'},
              'finish': {'type': 'string', 'description': 'Finish date (ISO 8601)'},
              'duration': {'type': 'string', 'description': 'Duration in ISO 8601'},
              'percentComplete': {'type': 'integer'},
              'notes': {'type': 'string'},
              'priority': {'type': 'integer'},
              'isMilestone': {'type': 'boolean'},
              'outlineLevel': {'type': 'integer'},
              'wbs': {'type': 'string'},
              'resourceUid': {
                'type': 'integer',
                'description':
                    'Resource UID to assign this task to (optional)',
              },
            },
          },
        ),
        _toolDef(
          'delete_task',
          'Delete a task from the project XML file by UID.',
          {
            'type': 'object',
            'required': ['uid'],
            'properties': {
              'filePath': {
                'type': 'string',
                'description': 'Absolute path to the MS Project XML file',
              },
              'uid': {
                'type': 'integer',
                'description': 'The task UID to delete',
              },
            },
          },
        ),
        _toolDef(
          'assign_task',
          'Assign a resource (team member) to a task. Creates an Assignment element in the XML.',
          {
            'type': 'object',
            'required': ['taskUid', 'resourceUid'],
            'properties': {
              'filePath': {
                'type': 'string',
                'description': 'Absolute path to the MS Project XML file',
              },
              'taskUid': {
                'type': 'integer',
                'description': 'The task UID to assign',
              },
              'resourceUid': {
                'type': 'integer',
                'description': 'The resource UID to assign to the task',
              },
            },
          },
        ),
        _toolDef(
          'get_project_summary',
          'Get a summary of the project: task counts, completion stats, date range.',
          {
            'type': 'object',
            'required': [],
            'properties': {
              'filePath': {
                'type': 'string',
                'description': 'Absolute path to the MS Project XML file',
              },
            },
          },
        ),
        _toolDef(
          'get_resource_workload',
          'Per-day workload breakdown for one or all team members over a date range. Returns, for each day in the range, the list of tasks assigned to each person plus whether the day is a weekend, project holiday, or personal day-off. Also reports gaps (working days with no assigned task). Use this for "who is free next week", "show TuanNL\'s load", "any gaps in the schedule".',
          {
            'type': 'object',
            'required': ['startDate', 'endDate'],
            'properties': {
              'filePath': {
                'type': 'string',
                'description': 'Absolute path to the MS Project XML file',
              },
              'startDate': {
                'type': 'string',
                'description': 'Range start (ISO 8601 date, e.g. 2026-04-13)',
              },
              'endDate': {
                'type': 'string',
                'description': 'Range end inclusive (ISO 8601 date, e.g. 2026-04-24)',
              },
              'resourceName': {
                'type': 'string',
                'description': 'Optional: limit to a single person (case-insensitive exact match)',
              },
            },
          },
        ),
        _toolDef(
          'list_days_off',
          'List days off (project holidays and personal leave) that overlap the given date range. Omit resourceName to get project holidays + all personal leave; pass resourceName to get one person\'s leave.',
          {
            'type': 'object',
            'required': [],
            'properties': {
              'filePath': {
                'type': 'string',
                'description': 'Absolute path to the MS Project XML file',
              },
              'startDate': {
                'type': 'string',
                'description': 'Optional range start (ISO 8601 date)',
              },
              'endDate': {
                'type': 'string',
                'description': 'Optional range end (ISO 8601 date)',
              },
              'resourceName': {
                'type': 'string',
                'description': 'Optional: filter to one person\'s leave (case-insensitive). Omit for project + all personal.',
              },
            },
          },
        ),
        _toolDef(
          'add_days_off',
          'Add a day-off entry. If resourceName is provided, it becomes personal leave on that member\'s calendar; otherwise it is added as a project-wide holiday on the base calendar.',
          {
            'type': 'object',
            'required': ['name', 'fromDate', 'toDate'],
            'properties': {
              'filePath': {
                'type': 'string',
                'description': 'Absolute path to the MS Project XML file',
              },
              'name': {
                'type': 'string',
                'description': 'Name/description (e.g. "Nghỉ lễ 30/4", "Nghỉ phép")',
              },
              'fromDate': {
                'type': 'string',
                'description': 'Start date inclusive (ISO 8601 date, e.g. 2026-04-30)',
              },
              'toDate': {
                'type': 'string',
                'description': 'End date inclusive (ISO 8601 date, e.g. 2026-05-01)',
              },
              'resourceName': {
                'type': 'string',
                'description': 'Optional: resource name. Omit for project-wide holiday.',
              },
            },
          },
        ),
        _toolDef(
          'remove_days_off',
          'Remove day-off entries overlapping the given date range. Without resourceName it only touches the project base calendar; with resourceName it only touches that person\'s calendar.',
          {
            'type': 'object',
            'required': ['fromDate', 'toDate'],
            'properties': {
              'filePath': {
                'type': 'string',
                'description': 'Absolute path to the MS Project XML file',
              },
              'fromDate': {
                'type': 'string',
                'description': 'Start date inclusive (ISO 8601 date)',
              },
              'toDate': {
                'type': 'string',
                'description': 'End date inclusive (ISO 8601 date)',
              },
              'resourceName': {
                'type': 'string',
                'description': 'Optional: limit removal to this resource\'s calendar',
              },
            },
          },
        ),
        _toolDef(
          'bulk_update_tasks',
          'Update many tasks in a single call. Pass a list of {uid, ...fields} objects. Fields use the same names as update_task. Much faster than calling update_task repeatedly.',
          {
            'type': 'object',
            'required': ['updates'],
            'properties': {
              'filePath': {
                'type': 'string',
                'description': 'Absolute path to the MS Project XML file',
              },
              'updates': {
                'type': 'array',
                'description': 'List of task updates. Each item must include uid plus any fields to change.',
                'items': {
                  'type': 'object',
                  'required': ['uid'],
                  'properties': {
                    'uid': {'type': 'integer'},
                    'name': {'type': 'string'},
                    'start': {'type': 'string'},
                    'finish': {'type': 'string'},
                    'duration': {'type': 'string'},
                    'percentComplete': {'type': 'integer'},
                    'notes': {'type': 'string'},
                    'priority': {'type': 'integer'},
                    'isMilestone': {'type': 'boolean'},
                    'isCritical': {'type': 'boolean'},
                  },
                },
              },
            },
          },
        ),
      ],
    };
  }

  Map<String, dynamic> _toolsCall(Map<String, dynamic> params) {
    final toolName = params['name'] as String?;
    final args = params['arguments'] as Map<String, dynamic>? ?? {};

    if (toolName == null) {
      throw _McpError(-32602, 'Missing tool name');
    }

    _log('Calling tool: $toolName');

    try {
      final result = _executeTool(toolName, args);
      return {
        'content': [
          {'type': 'text', 'text': jsonEncode(result)},
        ],
      };
    } catch (e) {
      return {
        'content': [
          {'type': 'text', 'text': 'Error: $e'},
        ],
        'isError': true,
      };
    }
  }

  /// Safely parse an integer from either int or String.
  int? _parseInt(dynamic value) {
    if (value == null) return null;
    if (value is int) return value;
    if (value is String) return int.tryParse(value);
    return null;
  }

  dynamic _executeTool(String name, Map<String, dynamic> args) {
    final filePath = _resolveFilePath(args['filePath'] as String?);

    switch (name) {
      case 'read_project':
        return ProjectXmlService.readProject(filePath);

      case 'list_tasks':
        return _listTasks(filePath, args);

      case 'list_resources':
        final data = ProjectXmlService.readProject(filePath);
        return {'resources': data['resources']};

      case 'get_task':
        final uid = _parseInt(args['uid']);
        if (uid == null) throw ArgumentError('uid is required');
        final data = ProjectXmlService.readProject(filePath);
        final tasks = data['tasks'] as List<Map<String, dynamic>>;
        final task = tasks.where((t) => t['uid'] == uid).firstOrNull;
        if (task == null) throw ArgumentError('Task UID $uid not found');
        return task;

      case 'update_task':
        final uid = _parseInt(args['uid']);
        if (uid == null) throw ArgumentError('uid is required');
        final rawFields = Map<String, dynamic>.from(args)
          ..remove('filePath')
          ..remove('uid');
        // Coerce integer fields that may arrive as strings
        if (rawFields.containsKey('percentComplete')) {
          rawFields['percentComplete'] = _parseInt(rawFields['percentComplete']);
        }
        if (rawFields.containsKey('priority')) {
          rawFields['priority'] = _parseInt(rawFields['priority']);
        }
        if (rawFields.containsKey('resourceUid')) {
          rawFields['resourceUid'] = _parseInt(rawFields['resourceUid']);
        }
        return ProjectXmlService.updateTask(filePath, uid, rawFields);

      case 'add_task':
        final resourceUid = _parseInt(args['resourceUid']);
        final fields = Map<String, dynamic>.from(args)
          ..remove('filePath')
          ..remove('resourceUid');
        final result = ProjectXmlService.addTask(filePath, fields);
        if (resourceUid != null) {
          final taskUid = result['uid'] as int;
          result['assignment'] =
              ProjectXmlService.assignTask(filePath, taskUid, resourceUid);
        }
        return result;

      case 'delete_task':
        final uid = _parseInt(args['uid']);
        if (uid == null) throw ArgumentError('uid is required');
        final deleted = ProjectXmlService.deleteTask(filePath, uid);
        return {'deleted': deleted, 'uid': uid};

      case 'assign_task':
        final taskUid = _parseInt(args['taskUid']);
        final resourceUid = _parseInt(args['resourceUid']);
        if (taskUid == null) throw ArgumentError('taskUid is required');
        if (resourceUid == null) throw ArgumentError('resourceUid is required');
        return ProjectXmlService.assignTask(filePath, taskUid, resourceUid);

      case 'get_project_summary':
        return _buildSummary(filePath);

      case 'get_resource_workload':
        return _getResourceWorkload(filePath, args);

      case 'list_days_off':
        return _listDaysOff(filePath, args);

      case 'add_days_off':
        return _addDaysOff(filePath, args);

      case 'remove_days_off':
        return _removeDaysOff(filePath, args);

      case 'bulk_update_tasks':
        final updatesRaw = args['updates'];
        if (updatesRaw is! List) {
          throw ArgumentError('updates must be a list');
        }
        final updates = updatesRaw
            .map((u) {
              final m = Map<String, dynamic>.from(u as Map);
              if (m.containsKey('uid')) m['uid'] = _parseInt(m['uid']);
              if (m.containsKey('percentComplete')) {
                m['percentComplete'] = _parseInt(m['percentComplete']);
              }
              if (m.containsKey('priority')) {
                m['priority'] = _parseInt(m['priority']);
              }
              return m;
            })
            .toList();
        return {
          'results': ProjectXmlService.bulkUpdateTasks(filePath, updates),
        };

      default:
        throw _McpError(-32602, 'Unknown tool: $name');
    }
  }

  // ── list_tasks with rich filters ─────────────────────────────────────────

  Map<String, dynamic> _listTasks(String filePath, Map<String, dynamic> args) {
    final data = ProjectXmlService.readProject(filePath);
    var tasks = data['tasks'] as List<Map<String, dynamic>>;

    final startDateStr = args['startDate'] as String?;
    final endDateStr = args['endDate'] as String?;
    final resourceUid = _parseInt(args['resourceUid']);
    final resourceName = (args['resourceName'] as String?)?.toLowerCase();
    final status = args['status'] as String?;
    final onlyMilestones = args['onlyMilestones'] as bool? ?? false;
    final onlyCritical = args['onlyCritical'] as bool? ?? false;
    final excludeSummary = args['excludeSummary'] as bool? ?? false;
    final nameContains =
        (args['nameContains'] as String?)?.toLowerCase();

    final rangeStart =
        startDateStr != null ? DateTime.tryParse(startDateStr) : null;
    final rangeEnd = endDateStr != null ? DateTime.tryParse(endDateStr) : null;
    final today = DateTime.now();

    // Resolve resourceName → uid if given
    int? filterResUid = resourceUid;
    if (filterResUid == null && resourceName != null) {
      final resources = data['resources'] as List<Map<String, dynamic>>;
      final match = resources
          .where((r) => (r['name'] as String).toLowerCase() == resourceName)
          .firstOrNull;
      if (match == null) {
        throw ArgumentError('Resource not found: ${args['resourceName']}');
      }
      filterResUid = match['uid'] as int;
    }

    tasks = tasks.where((t) {
      // Date overlap
      if (rangeStart != null || rangeEnd != null) {
        final taskStart = t['start'] != null
            ? DateTime.tryParse(t['start'] as String)
            : null;
        final taskFinish = t['finish'] != null
            ? DateTime.tryParse(t['finish'] as String)
            : null;
        if (taskStart == null || taskFinish == null) return false;
        if (rangeStart != null && taskFinish.isBefore(rangeStart)) return false;
        if (rangeEnd != null && taskStart.isAfter(rangeEnd)) return false;
      }

      // Resource
      if (filterResUid != null) {
        final uids = (t['resourceUids'] as List?)?.cast<int>() ?? const [];
        if (!uids.contains(filterResUid)) return false;
      }

      // Flags
      if (onlyMilestones && t['isMilestone'] != true) return false;
      if (onlyCritical && t['isCritical'] != true) return false;
      if (excludeSummary && t['isSummary'] == true) return false;

      // Name substring
      if (nameContains != null &&
          !(t['name'] as String).toLowerCase().contains(nameContains)) {
        return false;
      }

      // Status
      if (status != null) {
        final pc = (t['percentComplete'] as int?) ?? 0;
        final finish = t['finish'] != null
            ? DateTime.tryParse(t['finish'] as String)
            : null;
        switch (status) {
          case 'completed':
            if (pc != 100) return false;
            break;
          case 'inProgress':
            if (pc <= 0 || pc >= 100) return false;
            break;
          case 'notStarted':
            if (pc != 0) return false;
            break;
          case 'overdue':
            if (pc >= 100) return false;
            if (finish == null || !finish.isBefore(today)) return false;
            break;
        }
      }

      return true;
    }).toList();

    return {'tasks': tasks, 'count': tasks.length};
  }

  // ── get_resource_workload ────────────────────────────────────────────────

  Map<String, dynamic> _getResourceWorkload(
      String filePath, Map<String, dynamic> args) {
    final startDateStr = args['startDate'] as String?;
    final endDateStr = args['endDate'] as String?;
    if (startDateStr == null || endDateStr == null) {
      throw ArgumentError('startDate and endDate are required');
    }
    final start = DateTime.parse(startDateStr);
    final end = DateTime.parse(endDateStr);
    if (end.isBefore(start)) {
      throw ArgumentError('endDate must be on or after startDate');
    }
    final filterName = (args['resourceName'] as String?)?.toLowerCase();

    final data = ProjectXmlService.readProject(filePath);
    final tasks = (data['tasks'] as List).cast<Map<String, dynamic>>();
    final resources = (data['resources'] as List).cast<Map<String, dynamic>>();

    // Project + per-resource days off (overlapping range)
    final projectHolidays = ProjectXmlService.listDaysOff(
      filePath,
      from: start,
      to: end,
      resourceName: null,
    ).where((d) => d['owner'] == null).toList();
    final personalLeaves = <String, List<Map<String, dynamic>>>{};
    for (final r in resources) {
      final name = r['name'] as String;
      personalLeaves[name.toLowerCase()] = ProjectXmlService.listDaysOff(
        filePath,
        from: start,
        to: end,
        resourceName: name,
      );
    }

    bool dayInRanges(DateTime day, List<Map<String, dynamic>> ranges) {
      for (final r in ranges) {
        final f = DateTime.tryParse(r['fromDate'] as String);
        final t = DateTime.tryParse(r['toDate'] as String);
        if (f == null || t == null) continue;
        if (!day.isBefore(DateTime(f.year, f.month, f.day)) &&
            !day.isAfter(DateTime(t.year, t.month, t.day))) {
          return true;
        }
      }
      return false;
    }

    bool taskCoversDay(Map<String, dynamic> t, DateTime day) {
      final s = DateTime.tryParse(t['start'] as String? ?? '');
      final f = DateTime.tryParse(t['finish'] as String? ?? '');
      if (s == null || f == null) return false;
      final sd = DateTime(s.year, s.month, s.day);
      final fd = DateTime(f.year, f.month, f.day);
      return !day.isBefore(sd) && !day.isAfter(fd);
    }

    // Build per-resource report
    final filteredResources = filterName == null
        ? resources
        : resources
            .where((r) => (r['name'] as String).toLowerCase() == filterName)
            .toList();
    if (filterName != null && filteredResources.isEmpty) {
      throw ArgumentError('Resource not found: ${args['resourceName']}');
    }

    final report = <Map<String, dynamic>>[];
    for (final r in filteredResources) {
      final name = r['name'] as String;
      final uid = r['uid'] as int;
      final personLeave = personalLeaves[name.toLowerCase()] ?? const [];

      final days = <Map<String, dynamic>>[];
      final gaps = <String>[];
      var cursor = DateTime(start.year, start.month, start.day);
      final endDay = DateTime(end.year, end.month, end.day);

      while (!cursor.isAfter(endDay)) {
        final isWeekend =
            cursor.weekday == DateTime.saturday || cursor.weekday == DateTime.sunday;
        final isHoliday = dayInRanges(cursor, projectHolidays);
        final isPersonal = dayInRanges(cursor, personLeave);
        final dayTasks = tasks.where((t) {
          final uids = (t['resourceUids'] as List?)?.cast<int>() ?? const [];
          if (!uids.contains(uid)) return false;
          if (t['isSummary'] == true) return false;
          return taskCoversDay(t, cursor);
        }).map((t) => {
              'uid': t['uid'],
              'name': t['name'],
              'percentComplete': t['percentComplete'],
            }).toList();

        final dateStr = _formatDateOnly(cursor);
        days.add({
          'date': dateStr,
          'weekday': _weekdayName(cursor.weekday),
          'isWeekend': isWeekend,
          'isHoliday': isHoliday,
          'isPersonalLeave': isPersonal,
          'tasks': dayTasks,
        });

        if (!isWeekend && !isHoliday && !isPersonal && dayTasks.isEmpty) {
          gaps.add(dateStr);
        }

        cursor = cursor.add(const Duration(days: 1));
      }

      report.add({
        'resourceUid': uid,
        'resourceName': name,
        'group': r['group'],
        'days': days,
        'gaps': gaps,
      });
    }

    return {
      'startDate': _formatDateOnly(start),
      'endDate': _formatDateOnly(end),
      'resources': report,
    };
  }

  String _formatDateOnly(DateTime d) {
    String pad(int n) => n.toString().padLeft(2, '0');
    return '${d.year}-${pad(d.month)}-${pad(d.day)}';
  }

  String _weekdayName(int weekday) {
    const names = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
    return names[weekday - 1];
  }

  // ── days-off wrappers ────────────────────────────────────────────────────

  Map<String, dynamic> _listDaysOff(
      String filePath, Map<String, dynamic> args) {
    final from = args['startDate'] != null
        ? DateTime.tryParse(args['startDate'] as String)
        : null;
    final to = args['endDate'] != null
        ? DateTime.tryParse(args['endDate'] as String)
        : null;
    final resourceName = args['resourceName'] as String?;
    final entries = ProjectXmlService.listDaysOff(
      filePath,
      from: from,
      to: to,
      resourceName: resourceName,
    );
    return {'daysOff': entries, 'count': entries.length};
  }

  Map<String, dynamic> _addDaysOff(
      String filePath, Map<String, dynamic> args) {
    final name = args['name'] as String?;
    final fromStr = args['fromDate'] as String?;
    final toStr = args['toDate'] as String?;
    if (name == null || fromStr == null || toStr == null) {
      throw ArgumentError('name, fromDate, toDate are required');
    }
    final from = DateTime.parse(fromStr);
    final to = DateTime.parse(toStr);
    final resourceName = args['resourceName'] as String?;
    return ProjectXmlService.addDaysOff(
      filePath,
      fromDate: from,
      toDate: to,
      name: name,
      resourceName: resourceName,
    );
  }

  Map<String, dynamic> _removeDaysOff(
      String filePath, Map<String, dynamic> args) {
    final fromStr = args['fromDate'] as String?;
    final toStr = args['toDate'] as String?;
    if (fromStr == null || toStr == null) {
      throw ArgumentError('fromDate and toDate are required');
    }
    final from = DateTime.parse(fromStr);
    final to = DateTime.parse(toStr);
    final resourceName = args['resourceName'] as String?;
    final removed = ProjectXmlService.removeDaysOff(
      filePath,
      fromDate: from,
      toDate: to,
      resourceName: resourceName,
    );
    return {'removed': removed, 'count': removed.length};
  }

  Map<String, dynamic> _buildSummary(String filePath) {
    final data = ProjectXmlService.readProject(filePath);
    final tasks = data['tasks'] as List<Map<String, dynamic>>;
    final resources = data['resources'] as List<Map<String, dynamic>>;

    final total = tasks.length;
    final completed =
        tasks.where((t) => (t['percentComplete'] as int?) == 100).length;
    final inProgress = tasks
        .where((t) =>
            (t['percentComplete'] as int? ?? 0) > 0 &&
            (t['percentComplete'] as int? ?? 0) < 100)
        .length;
    final milestones = tasks.where((t) => t['isMilestone'] == true).length;
    final summaryTasks = tasks.where((t) => t['isSummary'] == true).length;

    return {
      'project': data['project'],
      'summary': {
        'totalTasks': total,
        'completedTasks': completed,
        'inProgressTasks': inProgress,
        'notStartedTasks': total - completed - inProgress,
        'milestones': milestones,
        'summaryTasks': summaryTasks,
        'resourceCount': resources.length,
        'completionRate':
            total > 0 ? '${(completed / total * 100).toStringAsFixed(1)}%' : '0%',
      },
    };
  }

  /// Resolve the MS Project XML path. If the caller passed one explicitly it
  /// wins; otherwise fall back to the app's shared state file that the Flutter
  /// app keeps up-to-date whenever the user opens or switches projects.
  String _resolveFilePath(String? path) {
    if (path != null && path.isNotEmpty) return path;

    final home = Platform.isWindows
        ? (Platform.environment['USERPROFILE'] ?? '')
        : (Platform.environment['HOME'] ?? '');
    final statePath = Platform.isWindows
        ? '$home\\.config\\project_manage\\current_project.txt'
        : '$home/.config/project_manage/current_project.txt';

    final file = File(statePath);
    if (!file.existsSync()) {
      throw ArgumentError(
          'No project open in the app and no filePath provided. '
          'Open a project in the Project Manager app or pass filePath.');
    }
    final resolved = file.readAsStringSync().trim();
    if (resolved.isEmpty) {
      throw ArgumentError(
          'No project currently open. Open a project in the Project Manager '
          'app or pass filePath explicitly.');
    }
    return resolved;
  }

  // ── Helpers ───────────────────────────────────────────────────────────────

  Map<String, dynamic> _toolDef(
      String name, String description, Map<String, dynamic> inputSchema) {
    return {
      'name': name,
      'description': description,
      'inputSchema': inputSchema,
    };
  }

  void _send(Map<String, dynamic> msg) {
    stdout.writeln(jsonEncode(msg));
  }

  void _log(String message) {
    stderr.writeln('[mcp] $message');
  }
}

class _McpError implements Exception {
  final int code;
  final String message;
  _McpError(this.code, this.message);
  @override
  String toString() => message;
}
