import 'dart:io';
import 'package:flutter/foundation.dart';
import 'ai_service.dart';

class ClaudeCodeService implements AiService {
  bool _authenticated = false;
  final List<Map<String, String>> _history = [];

  /// Exposed for testing only.
  @visibleForTesting
  int get historyLength => _history.length;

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
    // Not concurrent-safe: calling this method while another call is in flight
    // will produce interleaved history. The UI prevents this with an _isSending flag.
    // Build system prompt with history context
    final fullSystem = _buildSystemWithHistory(systemContext);

    // Current user message goes to -p; history here contains only prior turns.
    _history.add({'role': 'user', 'content': userMessage});

    final result = await _run(
      _claudeCmd,
      ['--print', '-p', userMessage, '--system', fullSystem],
      timeout: 30,
    );

    if (result.exitCode != 0) {
      _history.removeLast();
      final err = result.stderr.toString().trim();
      if (err.toLowerCase().contains('login') ||
          err.toLowerCase().contains('auth') ||
          err.toLowerCase().contains('unauthorized')) {
        _authenticated = false;
        throw Exception('Not logged in. Please run `claude login`.');
      }
      throw Exception('Claude error: $err');
    }

    final reply = result.stdout.toString().trim();
    if (reply.isEmpty) {
      _history.removeLast();
      throw Exception('No response from Claude.');
    }

    _history.add({'role': 'assistant', 'content': reply});
    return reply;
  }

  /// Appends prior conversation turns to the system context so Claude
  /// has conversation history (CLI does not support multi-turn natively).
  String _buildSystemWithHistory(String systemContext) {
    if (_history.isEmpty) return systemContext;
    final buf = StringBuffer(systemContext);
    buf.writeln('\n--- Conversation so far ---');
    for (final turn in _history) {
      final role = turn['role'] == 'user' ? 'User' : 'Assistant';
      buf.writeln('$role: ${turn['content']}');
    }
    return buf.toString();
  }
}
