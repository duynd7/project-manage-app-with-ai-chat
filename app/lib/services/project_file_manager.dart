import 'dart:io';
import 'package:xml/xml.dart';

/// Utility for direct file manipulation of project files
/// This allows AI agents to read and write project files directly
class ProjectFileManager {
  /// Read a project file and return parsed content
  static Future<Map<String, dynamic>> readFile(String filePath) async {
    final file = File(filePath);
    if (!await file.exists()) {
      throw FileSystemException('File not found', filePath);
    }

    final content = await file.readAsString();
    final document = XmlDocument.parse(content);

    return _extractProjectData(document, filePath);
  }

  /// Write project data back to file
  static Future<void> writeFile(
    String filePath,
    Map<String, dynamic> projectData,
  ) async {
    // Create XML structure
    final builder = XmlBuilder();

    builder.processing('xml', 'version="1.0" encoding="UTF-8"');
    builder.element('Project', nest: () {
      // Project metadata
      _buildProjectMetadata(builder, projectData);

      // Tasks
      _buildTasksSection(builder, projectData['tasks'] as List? ?? []);

      // Resources
      _buildResourcesSection(builder, projectData['resources'] as List? ?? []);
    });

    final xmlString = builder.buildDocument().toXmlString(pretty: true);
    await File(filePath).writeAsString(xmlString);
  }

  /// Append a task to existing project file
  static Future<void> appendTask(
    String filePath,
    Map<String, dynamic> taskData,
  ) async {
    final file = File(filePath);
    final content = await file.readAsString();
    final document = XmlDocument.parse(content);

    // Find Tasks element or create it
    final project = document.rootElement;
    var tasksElement = project.findElements('Tasks').firstOrNull;

    if (tasksElement == null) {
      tasksElement = XmlElement(XmlName('Tasks'));
      project.children.add(tasksElement);
    }

    // Build Task element
    final taskElement = _buildTaskElement(taskData);
    tasksElement.children.add(taskElement);

    // Write back
    await file.writeAsString(document.toXmlString(pretty: true));
  }

  /// Update an existing task in the file
  static Future<void> updateTask(
    String filePath,
    String taskId,
    Map<String, dynamic> updates,
  ) async {
    final file = File(filePath);
    final content = await file.readAsString();
    final document = XmlDocument.parse(content);

    // Find the task by UID
    final tasksElement = document.rootElement.findElements('Tasks').firstOrNull;
    if (tasksElement == null) {
      throw Exception('No tasks found in project');
    }

    bool found = false;
    for (final taskElement in tasksElement.findElements('Task')) {
      final uid = taskElement.findElements('UID').firstOrNull?.innerText;
      if (uid == taskId || uid == taskId.replaceFirst('task_', '')) {
        _applyTaskUpdates(taskElement, updates);
        found = true;
        break;
      }
    }

    if (!found) {
      throw Exception('Task not found: $taskId');
    }

    await file.writeAsString(document.toXmlString(pretty: true));
  }

  /// Delete a task from the file
  static Future<void> deleteTask(String filePath, String taskId) async {
    final file = File(filePath);
    final content = await file.readAsString();
    final document = XmlDocument.parse(content);

    final tasksElement = document.rootElement.findElements('Tasks').firstOrNull;
    if (tasksElement == null) return;

    for (final taskElement in tasksElement.findElements('Task')) {
      final uid = taskElement.findElements('UID').firstOrNull?.innerText;
      if (uid == taskId || uid == taskId.replaceFirst('task_', '')) {
        tasksElement.children.remove(taskElement);
        break;
      }
    }

    await file.writeAsString(document.toXmlString(pretty: true));
  }

  /// Get project statistics from file
  static Future<Map<String, dynamic>> getStatistics(String filePath) async {
    final file = File(filePath);
    final content = await file.readAsString();
    final document = XmlDocument.parse(content);

    final tasksElement = document.rootElement.findElements('Tasks').firstOrNull;
    final resourcesElement = document.rootElement.findElements('Resources').firstOrNull;

    int taskCount = 0;
    int completedTasks = 0;
    int milestoneCount = 0;
    int totalDuration = 0;
    int totalWork = 0;

    if (tasksElement != null) {
      for (final task in tasksElement.findElements('Task')) {
        taskCount++;

        final percentComplete = task.findElements('PercentComplete').firstOrNull;
        if (percentComplete != null) {
          final value = int.tryParse(percentComplete.innerText) ?? 0;
          if (value == 100) completedTasks++;
        }

        final milestone = task.findElements('Milestone').firstOrNull;
        if (milestone != null && milestone.innerText == '1') {
          milestoneCount++;
        }

        final duration = task.findElements('Duration').firstOrNull;
        if (duration != null) {
          totalDuration += _parseDuration(duration.innerText);
        }

        final work = task.findElements('Work').firstOrNull;
        if (work != null) {
          totalWork += _parseDuration(work.innerText);
        }
      }
    }

    int resourceCount = 0;
    if (resourcesElement != null) {
      resourceCount = resourcesElement.findElements('Resource').length;
    }

    return {
      'taskCount': taskCount,
      'completedTasks': completedTasks,
      'milestoneCount': milestoneCount,
      'resourceCount': resourceCount,
      'totalDuration': totalDuration,
      'totalWork': totalWork,
      'completionRate': taskCount > 0
          ? (completedTasks / taskCount * 100).toStringAsFixed(1)
          : '0.0',
    };
  }

  // Private helper methods

  static Map<String, dynamic> _extractProjectData(XmlDocument document, String filePath) {
    final project = document.rootElement;

    return {
      'filePath': filePath,
      'name': project.findElements('Name').firstOrNull?.innerText ?? '',
      'startDate': project.findElements('StartDate').firstOrNull?.innerText,
      'finishDate': project.findElements('FinishDate').firstOrNull?.innerText,
    };
  }

  static void _buildProjectMetadata(XmlBuilder builder, Map<String, dynamic> data) {
    builder.element('Name', nest: () {
      builder.text(data['name'] as String? ?? 'Untitled Project');
    });

    if (data['startDate'] != null) {
      builder.element('StartDate', nest: () {
        builder.text(data['startDate'] as String);
      });
    }

    if (data['finishDate'] != null) {
      builder.element('FinishDate', nest: () {
        builder.text(data['finishDate'] as String);
      });
    }
  }

  static void _buildTasksSection(XmlBuilder builder, List tasks) {
    builder.element('Tasks', nest: () {
      for (final task in tasks) {
        final t = task as Map<String, dynamic>;
        builder.element('Task', nest: () {
          if (t['id'] != null) {
            builder.element('UID', nest: () {
              builder.text((t['id'] as String).replaceFirst('task_', ''));
            });
          }
          builder.element('Name', nest: () {
            builder.text(t['name'] as String? ?? '');
          });
          if (t['duration'] != null) {
            builder.element('Duration', nest: () {
              builder.text(_formatDuration(t['duration'] as int));
            });
          }
          if (t['startDate'] != null) {
            builder.element('Start', nest: () {
              builder.text(t['startDate'] as String);
            });
          }
          if (t['finishDate'] != null) {
            builder.element('Finish', nest: () {
              builder.text(t['finishDate'] as String);
            });
          }
          if (t['percentComplete'] != null) {
            builder.element('PercentComplete', nest: () {
              builder.text(t['percentComplete'].toString());
            });
          }
          if (t['isMilestone'] == true) {
            builder.element('Milestone', nest: () {
              builder.text('1');
            });
          }
          if (t['predecessorIds'] != null) {
            builder.element('PredecessorLink', nest: () {
              builder.element('PredecessorUID', nest: () {
                builder.text(t['predecessorIds'] as String);
              });
            });
          }
        });
      }
    });
  }

  static XmlNode _buildTaskElement(Map<String, dynamic> task) {
    return XmlElement(XmlName('Task'), [], [
      if (task['id'] != null)
        XmlElement(XmlName('UID'), [], [
          XmlText((task['id'] as String).replaceFirst('task_', '')),
        ]),
      XmlElement(XmlName('Name'), [], [XmlText(task['name'] as String? ?? '')]),
      if (task['duration'] != null)
        XmlElement(XmlName('Duration'), [], [
          XmlText(_formatDuration(task['duration'] as int)),
        ]),
      if (task['startDate'] != null)
        XmlElement(XmlName('Start'), [], [
          XmlText(task['startDate'] as String),
        ]),
      if (task['finishDate'] != null)
        XmlElement(XmlName('Finish'), [], [
          XmlText(task['finishDate'] as String),
        ]),
      if (task['percentComplete'] != null)
        XmlElement(XmlName('PercentComplete'), [], [
          XmlText(task['percentComplete'].toString()),
        ]),
      if (task['isMilestone'] == true)
        XmlElement(XmlName('Milestone'), [], [XmlText('1')]),
      if (task['predecessorIds'] != null)
        XmlElement(XmlName('PredecessorLink'), [], [
          XmlElement(XmlName('PredecessorUID'), [], [
            XmlText(task['predecessorIds'] as String),
          ]),
        ]),
    ]);
  }

  static void _buildResourcesSection(XmlBuilder builder, List resources) {
    builder.element('Resources', nest: () {
      for (final resource in resources) {
        builder.element('Resource', nest: () {
          if (resource['id'] != null) {
            builder.element('UID', nest: () {
              builder.text((resource['id'] as String).replaceFirst('res_', ''));
            });
          }
          builder.element('Name', nest: () {
            builder.text(resource['name'] as String? ?? '');
          });
          if (resource['type'] != null) {
            builder.element('Type', nest: () {
              builder.text(resource['type'] as String? ?? 'Work');
            });
          }
        });
      }
    });
  }

  static void _applyTaskUpdates(XmlElement taskElement, Map<String, dynamic> updates) {
    for (final entry in updates.entries) {
      final key = entry.key;
      final value = entry.value;

      var element = taskElement.findElements(_mapKeyToXmlName(key)).firstOrNull;

      if (element != null) {
        element.innerText = _formatValue(key, value);
      } else if (value != null) {
        taskElement.children.add(XmlElement(XmlName(_mapKeyToXmlName(key)), [], [
          XmlText(_formatValue(key, value)),
        ]));
      }
    }
  }

  static String _mapKeyToXmlName(String key) {
    switch (key) {
      case 'name':
        return 'Name';
      case 'duration':
        return 'Duration';
      case 'startDate':
        return 'Start';
      case 'finishDate':
        return 'Finish';
      case 'percentComplete':
        return 'PercentComplete';
      case 'work':
        return 'Work';
      case 'isMilestone':
        return 'Milestone';
      case 'predecessorIds':
        return 'PredecessorLink';
      default:
        return key;
    }
  }

  static String _formatValue(String key, dynamic value) {
    switch (key) {
      case 'isMilestone':
        return value == true ? '1' : '0';
      case 'duration':
      case 'work':
        return _formatDuration(value as int? ?? 0);
      default:
        return value.toString();
    }
  }

  static String _formatDuration(int minutes) {
    final hours = minutes ~/ 60;
    final mins = minutes % 60;
    return 'PT${hours}H${mins}M0S';
  }

  static int _parseDuration(String text) {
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

    return int.tryParse(text) ?? 0;
  }
}
