import 'dart:convert';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;
import 'package:url_launcher/url_launcher.dart';
import '../models/task.dart';
import '../models/resource.dart';

class ClaudeService {
  static const _storage = FlutterSecureStorage();
  static const _apiKeyStorageKey = 'claude_api_key';
  static const _apiUrl =
      'https://api.anthropic.com/v1/messages';
  static const _model = 'claude-sonnet-4-6';

  // In-memory conversation history (session only)
  final List<Map<String, String>> _history = [];

  /// Returns true if an API key is saved.
  Future<bool> get isAuthenticated async {
    final key = await _storage.read(key: _apiKeyStorageKey);
    return key != null && key.isNotEmpty;
  }

  /// Saves [apiKey] securely.
  Future<void> saveApiKey(String apiKey) async {
    await _storage.write(key: _apiKeyStorageKey, value: apiKey);
  }

  /// Clears the saved API key.
  Future<void> clearApiKey() async {
    await _storage.delete(key: _apiKeyStorageKey);
    _history.clear();
  }

  /// Opens the Anthropic console in the browser so the user can get their key.
  Future<void> openApiKeyPage() async {
    final uri = Uri.parse('https://console.anthropic.com/settings/keys');
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
  }

  /// Builds the system prompt context from current filtered project data.
  /// Only includes [members] (not backup resources).
  static String buildContext({
    required String projectName,
    required DateTime windowStart,
    required DateTime windowEnd,
    required List<Task> tasks,
    required List<Resource> members,
  }) {
    final buf = StringBuffer();
    buf.writeln('You are a project management assistant.');
    buf.writeln('Project: $projectName');
    buf.writeln(
        'Showing: ${windowStart.toIso8601String().substring(0, 10)} '
        'to ${windowEnd.toIso8601String().substring(0, 10)}');
    buf.writeln();

    final actualMembers = members.where((r) => r.isMember).toList();
    if (actualMembers.isNotEmpty) {
      buf.writeln('Team members: ${actualMembers.map((r) => r.name).join(', ')}');
    }

    if (tasks.isNotEmpty) {
      buf.writeln();
      buf.writeln('Tasks in window:');
      for (final t in tasks) {
        final start = t.startDate?.toIso8601String().substring(0, 10) ?? '-';
        final end = t.finishDate?.toIso8601String().substring(0, 10) ?? '-';
        final pct = t.percentComplete ?? 0;
        final assignee = actualMembers
            .where((r) => r.id == t.resourceId)
            .map((r) => r.name)
            .firstOrNull ?? 'Unassigned';
        buf.writeln(
            '- ${t.name} [$start → $end, $pct%, $assignee]');
      }
    }

    return buf.toString();
  }

  /// Sends [userMessage] to Claude with the project context as system prompt.
  /// Returns Claude's reply or throws on error.
  Future<String> sendMessage({
    required String userMessage,
    required String systemContext,
  }) async {
    final apiKey = await _storage.read(key: _apiKeyStorageKey);
    if (apiKey == null || apiKey.isEmpty) {
      throw Exception('No API key configured');
    }

    _history.add({'role': 'user', 'content': userMessage});

    final body = jsonEncode({
      'model': _model,
      'max_tokens': 1024,
      'system': systemContext,
      'messages': _history,
    });

    final response = await http.post(
      Uri.parse(_apiUrl),
      headers: {
        'x-api-key': apiKey,
        'anthropic-version': '2023-06-01',
        'content-type': 'application/json',
      },
      body: body,
    );

    if (response.statusCode != 200) {
      _history.removeLast(); // remove failed message
      throw Exception(
          'Claude API error ${response.statusCode}: ${response.body}');
    }

    final data = jsonDecode(response.body) as Map<String, dynamic>;
    final reply =
        (data['content'] as List).first['text'] as String;

    _history.add({'role': 'assistant', 'content': reply});
    return reply;
  }

  void clearHistory() => _history.clear();
}
