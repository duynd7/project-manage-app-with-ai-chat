import 'dart:io';
import 'ai_service.dart';

class ClaudeCodeService implements AiService {
  bool _authenticated = false;
  final List<Map<String, String>> _history = [];

  @override
  String get name => 'Claude';

  @override
  bool get isAuthenticatedSync => _authenticated;

  @override
  Future<bool> get isAuthenticated async {
    _authenticated = await _detectClaude();
    return _authenticated;
  }

  /// Returns true if `claude` CLI is found and has a valid session.
  Future<bool> _detectClaude() async {
    // Step 1: check binary exists
    final which = await _run(_claudeCmd, ['--version'], timeout: 5);
    if (which.exitCode != 0) return false;

    // Step 2: probe session with a minimal message
    final probe = await _run(
      _claudeCmd,
      ['--print', '-p', 'ping', '--system', ''],
      timeout: 10,
    );
    // If output contains any text and exit is 0, session is valid
    return probe.exitCode == 0 && probe.stdout.toString().trim().isNotEmpty;
  }

  /// On Windows `claude` may be `claude.cmd`.
  late final String _claudeCmd = Platform.isWindows ? 'claude.cmd' : 'claude';

  Future<ProcessResult> _run(
    String cmd,
    List<String> args, {
    required int timeout,
  }) async {
    try {
      return await Process.run(cmd, args).timeout(
        Duration(seconds: timeout),
        onTimeout: () => ProcessResult(-1, 1, '', 'timeout'),
      );
    } on ProcessException catch (_) {
      return ProcessResult(-1, 1, '', 'not found');
    } on OSError catch (_) {
      return ProcessResult(-1, 1, '', 'not found');
    }
  }

  /// Not applicable — ClaudeCodeService uses CLI session auth, not an API key.
  @override
  Future<void> saveApiKey(String apiKey) async {}

  @override
  Future<void> clearApiKey() async {
    _authenticated = false;
    _history.clear();
  }

  /// Not applicable — login is handled externally via `claude login` in terminal.
  @override
  Future<void> openApiKeyPage() async {}

  @override
  void clearHistory() => _history.clear();

  @override
  Future<String> sendMessage({
    required String userMessage,
    required String systemContext,
  }) async {
    throw UnimplementedError('sendMessage not yet implemented');
  }
}
