import 'package:flutter_test/flutter_test.dart';
import 'package:project_manage/models/resource.dart';
import 'package:project_manage/models/task.dart';
import 'package:project_manage/services/export_service.dart';

void main() {
  group('ExportService', () {
    final members = [
      Resource(
        id: 'r1', projectId: 'p1', name: 'Alice',
        type: ResourceType.member,
        isEnterprise: false, isGeneric: false, taskIds: [],
      ),
      Resource(
        id: 'r2', projectId: 'p1', name: 'BackupSlot',
        type: ResourceType.backup,
        isEnterprise: false, isGeneric: false, taskIds: [],
      ),
    ];

    final tasks = [
      Task(
        id: 't1', projectId: 'p1', name: 'Design Phase',
        durationDays: 3,
        startDate: DateTime(2026, 3, 23),
        finishDate: DateTime(2026, 3, 25),
        resourceId: 'r1',
        constraintType: TaskConstraint.asSoonAsPossible,
        type: TaskType.fixedUnits,
        isMilestone: false, isSummary: false, isCritical: false,
      ),
    ];

    test('task list HTML contains member name but not backup', () {
      final html = ExportService.buildTaskListHtml(
        projectName: 'Alpha',
        windowStart: DateTime(2026, 3, 16),
        windowEnd: DateTime(2026, 4, 13),
        tasks: tasks,
        members: members,
      );
      expect(html, contains('Alice'));
      expect(html, contains('Design Phase'));
      expect(html, isNot(contains('BackupSlot')));
    });

    test('task list HTML is valid HTML structure', () {
      final html = ExportService.buildTaskListHtml(
        projectName: 'Test',
        windowStart: DateTime(2026, 3, 16),
        windowEnd: DateTime(2026, 4, 13),
        tasks: [],
        members: [],
      );
      expect(html, contains('<!DOCTYPE html>'));
      expect(html, contains('<table'));
      expect(html, contains('</html>'));
    });
  });
}
