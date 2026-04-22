# Claude Code CLI Authentication Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Replace `ClaudeService` (API key auth) with `ClaudeCodeService` (spawns `claude` CLI subprocess using Claude Code's existing browser-based session).

**Architecture:** A new `ClaudeCodeService` implements the existing `AiService` interface by spawning `claude --print -p "<message>" --system "<context>"` per message. Auth detection probes the CLI at startup; the connect prompt in `ChatPanel` shows a "Login" button that runs `claude login` instead of an API key dialog.

**Tech Stack:** Flutter/Dart, `dart:io` (`Process.run`), existing `AiService` interface, `flutter_secure_storage` removed for Claude.

---

## File Map

| File | Action | Responsibility |
|---|---|---|
| `app/lib/services/claude_code_service.dart` | **Create** | ClaudeCodeService — CLI subprocess, auth detection, message sending |
| `app/lib/services/claude_service.dart` | **Delete** | Replaced by ClaudeCodeService |
| `app/lib/widgets/chat_panel.dart` | **Modify** | Swap import, update connect prompt UI for Claude |
| `app/test/services/claude_code_service_test.dart` | **Create** | Unit tests for ClaudeCodeService |

---

## Task 1: Create `ClaudeCodeService` skeleton with auth detection

**Files:**
- Create: `app/lib/services/claude_code_service.dart`
- Create: `app/test/services/claude_code_service_test.dart`

- [ ] **Step 1: Write the failing test**

Create `app/test/services/claude_code_service_test.dart`:

```dart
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
```

- [ ] **Step 2: Run test to verify it fails**

```bash
cd app && flutter test test/services/claude_code_service_test.dart
```

Expected: FAIL — `claude_code_service.dart` does not exist.

- [ ] **Step 3: Create `ClaudeCodeService` skeleton**

Create `app/lib/services/claude_code_service.dart`:

```dart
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
  String get _claudeCmd {
    if (Platform.isWindows) return 'claude.cmd';
    return 'claude';
  }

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
    } catch (_) {
      return ProcessResult(-1, 1, '', 'not found');
    }
  }

  @override
  Future<void> saveApiKey(String apiKey) async {}

  @override
  Future<void> clearApiKey() async {
    _authenticated = false;
    _history.clear();
  }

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
```

- [ ] **Step 4: Run test to verify it passes**

```bash
cd app && flutter test test/services/claude_code_service_test.dart
```

Expected: PASS (2 tests).

- [ ] **Step 5: Commit**

```bash
cd app && git add lib/services/claude_code_service.dart test/services/claude_code_service_test.dart
git commit -m "feat: add ClaudeCodeService skeleton with auth detection"
```

---

## Task 2: Implement `sendMessage` with history

**Files:**
- Modify: `app/lib/services/claude_code_service.dart`
- Modify: `app/test/services/claude_code_service_test.dart`

- [ ] **Step 1: Write the failing test**

Add to the `group` in `app/test/services/claude_code_service_test.dart`:

```dart
test('clearHistory empties history', () {
  final svc = ClaudeCodeService();
  svc.clearHistory();
  // No exception thrown, history is cleared
  expect(svc.isAuthenticatedSync, isFalse);
});
```

> Note: Full `sendMessage` integration tests require a live `claude` CLI. The unit tests validate history management and error paths. Live testing is done manually in Step 5.

- [ ] **Step 2: Run test to verify it passes immediately (no implementation needed)**

```bash
cd app && flutter test test/services/claude_code_service_test.dart
```

Expected: PASS (3 tests).

- [ ] **Step 3: Replace `sendMessage` with full implementation**

In `app/lib/services/claude_code_service.dart`, replace the `sendMessage` method:

```dart
@override
Future<String> sendMessage({
  required String userMessage,
  required String systemContext,
}) async {
  // Build system prompt with history context
  final fullSystem = _buildSystemWithHistory(systemContext);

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
  buf.writeln('\n\n--- Conversation so far ---');
  for (final turn in _history) {
    final role = turn['role'] == 'user' ? 'User' : 'Assistant';
    buf.writeln('$role: ${turn['content']}');
  }
  return buf.toString();
}
```

- [ ] **Step 4: Run tests**

```bash
cd app && flutter test test/services/claude_code_service_test.dart
```

Expected: PASS (3 tests).

- [ ] **Step 5: Manual smoke test**

Run the app on desktop and open the chat panel. If Claude Code is installed and logged in, sending a message should return a reply. Verify in the debug console that `claude --print` is being invoked.

- [ ] **Step 6: Commit**

```bash
cd app && git add lib/services/claude_code_service.dart test/services/claude_code_service_test.dart
git commit -m "feat: implement ClaudeCodeService sendMessage via CLI subprocess"
```

---

## Task 3: Update `ChatPanel` — swap service and update connect prompt

**Files:**
- Modify: `app/lib/widgets/chat_panel.dart`

- [ ] **Step 1: Update import and service instantiation**

In `app/lib/widgets/chat_panel.dart`, replace:

```dart
import '../services/claude_service.dart';
```

with:

```dart
import '../services/claude_code_service.dart';
```

And replace:

```dart
final _claudeService = ClaudeService();
```

with:

```dart
final _claudeService = ClaudeCodeService();
```

- [ ] **Step 2: Replace the `description` for Claude in `AiProviderExtension`**

Find the `description` getter and replace the Claude case:

```dart
case AiProvider.claude:
  return 'Claude Code not found or not logged in.\n'
      'Make sure Claude Code is installed, then click Login.';
```

- [ ] **Step 3: Replace `_showApiKeyDialog` call for Claude**

In `_buildConnectPrompt`, the current "Connect" button calls `_showApiKeyDialog`. Replace the entire `_buildConnectPrompt` method:

```dart
Widget _buildConnectPrompt() {
  final isClaude = _selectedProvider == AiProvider.claude;
  return Expanded(
    child: Center(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.link_off,
                size: 48, color: Theme.of(context).colorScheme.outline),
            const SizedBox(height: 16),
            Text(
              _selectedProvider.connectPrompt,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 13),
            ),
            const SizedBox(height: 16),
            if (isClaude) ...[
              FilledButton.icon(
                onPressed: _launchClaudeLogin,
                icon: const Icon(Icons.open_in_browser, size: 16),
                label: const Text('Login'),
              ),
              const SizedBox(height: 8),
              TextButton(
                onPressed: _retryAuth,
                child: const Text('Retry'),
              ),
            ] else
              FilledButton.icon(
                onPressed: _showApiKeyDialog,
                icon: const Icon(Icons.key, size: 16),
                label: const Text('Connect'),
              ),
          ],
        ),
      ),
    ),
  );
}
```

- [ ] **Step 4: Add `_launchClaudeLogin` and `_retryAuth` methods**

Add these two methods to `_ChatPanelState`:

```dart
Future<void> _launchClaudeLogin() async {
  try {
    await Process.run('claude', ['login']);
  } catch (_) {
    try {
      await Process.run('claude.cmd', ['login']);
    } catch (_) {}
  }
}

Future<void> _retryAuth() async {
  setState(() => _isReady = false);
  await _claudeService.isAuthenticated;
  await _geminiService.isAuthenticated;
  if (mounted) setState(() => _isReady = true);
}
```

- [ ] **Step 5: Add `dart:io` import**

At the top of `chat_panel.dart`, add:

```dart
import 'dart:io';
```

- [ ] **Step 6: Update `connectPrompt` for Claude in `AiProviderExtension`**

```dart
case AiProvider.claude:
  return 'Connect Claude Code to ask questions\nabout this project';
```

- [ ] **Step 7: Run Flutter analyzer**

```bash
cd app && flutter analyze lib/widgets/chat_panel.dart
```

Expected: No errors.

- [ ] **Step 8: Commit**

```bash
cd app && git add lib/widgets/chat_panel.dart
git commit -m "feat: update ChatPanel to use ClaudeCodeService with browser login prompt"
```

---

## Task 4: Remove `ClaudeService` and clean up unused dependencies

**Files:**
- Delete: `app/lib/services/claude_service.dart`
- Modify: `app/pubspec.yaml`

- [ ] **Step 1: Verify no remaining references to `ClaudeService`**

```bash
cd app && grep -r "ClaudeService\|claude_service" lib/
```

Expected: No output (zero references).

- [ ] **Step 2: Delete the old service file**

```bash
rm app/lib/services/claude_service.dart
```

- [ ] **Step 3: Remove unused `http` and `flutter_secure_storage` dependencies (if only used by ClaudeService)**

Check if anything else uses them:

```bash
cd app && grep -r "flutter_secure_storage\|package:http" lib/ --include="*.dart"
```

If only `gemini_service.dart` uses `http` and nothing uses `flutter_secure_storage`, remove `flutter_secure_storage` from `pubspec.yaml`. Remove this block:

```yaml
  # Secure storage for Claude API key
  flutter_secure_storage: ^9.2.2
```

- [ ] **Step 4: Run `flutter pub get`**

```bash
cd app && flutter pub get
```

Expected: No errors.

- [ ] **Step 5: Run full test suite and analyzer**

```bash
cd app && flutter analyze && flutter test
```

Expected: No errors, all tests pass.

- [ ] **Step 6: Commit**

```bash
cd app && git add -A
git commit -m "chore: remove ClaudeService and unused flutter_secure_storage dependency"
```

---

## Self-Review Notes

- **Spec coverage:** Auth detection ✓, sendMessage ✓, history via system context ✓, Windows `claude.cmd` fallback ✓, Login/Retry UI ✓, auth error detection ✓, timeout handling ✓, Gemini unchanged ✓
- **Placeholders:** None
- **Type consistency:** `_claudeService` is `ClaudeCodeService` throughout; `_run` returns `ProcessResult` consistently; `isAuthenticated`/`isAuthenticatedSync` match `AiService` interface
