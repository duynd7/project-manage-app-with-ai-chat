import 'package:flutter_test/flutter_test.dart';
import 'package:project_manage/services/claude_code_service.dart';

void main() {
  group('ClaudeCodeService', () {
    test('name returns Claude', () {
      final svc = ClaudeCodeService();
      expect(svc.name, equals('Claude'));
    });

    test('isAuthenticatedSync is false before init', () {
      final svc = ClaudeCodeService();
      expect(svc.isAuthenticatedSync, isFalse);
    });
  });
}
