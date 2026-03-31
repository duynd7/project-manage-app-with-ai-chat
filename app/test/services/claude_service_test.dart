import 'package:flutter_test/flutter_test.dart';
import 'package:project_manage/models/resource.dart';
import 'package:project_manage/services/claude_service.dart';

void main() {
  group('ClaudeService.buildContext', () {
    test('includes project name', () {
      final context = ClaudeService.buildContext(
        projectName: 'Alpha Project',
        windowStart: DateTime(2026, 3, 16),
        windowEnd: DateTime(2026, 4, 13),
        tasks: [],
        members: [],
      );
      expect(context, contains('Alpha Project'));
    });

    test('excludes backup resources', () {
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
      final context = ClaudeService.buildContext(
        projectName: 'Test',
        windowStart: DateTime(2026, 3, 16),
        windowEnd: DateTime(2026, 4, 13),
        tasks: [],
        members: members,
      );
      expect(context, contains('Alice'));
      expect(context, isNot(contains('BackupSlot')));
    });
  });
}
