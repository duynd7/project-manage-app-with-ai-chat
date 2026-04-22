import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_pty/flutter_pty.dart';
import 'package:provider/provider.dart';
import 'package:xterm/xterm.dart';

import '../providers/project_provider.dart';

/// Embedded system shell (pwsh / bash / zsh) rooted at the current project's
/// directory. Behaves like a regular terminal — the user runs `claude`,
/// `git`, or whatever they want. MCP already knows which project is open via
/// the shared state file, so `claude` launched from here sees the right
/// context without any extra plumbing.
///
/// Respawns on project switch; manual Restart button in the header.
class TerminalPanel extends StatefulWidget {
  const TerminalPanel({super.key});

  @override
  State<TerminalPanel> createState() => _TerminalPanelState();
}

class _TerminalPanelState extends State<TerminalPanel> {
  late final Terminal _terminal;
  final FocusNode _focusNode = FocusNode();
  final TextEditingController _inputController = TextEditingController();
  final FocusNode _inputFocusNode = FocusNode();
  Pty? _pty;
  bool _alive = false;
  String? _lastWorkingDir;
  double _width = 420;
  static const double _minWidth = 240;
  static const double _maxWidth = 1000;

  @override
  void initState() {
    super.initState();
    _terminal = Terminal(maxLines: 10000);
    _terminal.onOutput = (data) => _pty?.write(utf8.encode(data));
    _terminal.onResize = (w, h, _, _) => _pty?.resize(h, w);

    // Spawn once the provider has had a chance to load the last project.
    WidgetsBinding.instance.addPostFrameCallback((_) => _spawn());
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // React to project switches: if the cwd changed, respawn.
    final newDir = _resolveWorkingDir(context.read<ProjectProvider>());
    if (_alive && newDir != _lastWorkingDir) {
      _spawn();
    }
  }

  String _resolveWorkingDir(ProjectProvider provider) {
    final path = provider.currentProject?.filePath;
    if (path != null && path.isNotEmpty) {
      return File(path).parent.path;
    }
    return Platform.isWindows
        ? (Platform.environment['USERPROFILE'] ?? Directory.current.path)
        : (Platform.environment['HOME'] ?? Directory.current.path);
  }

  void _spawn() {
    _pty?.kill();

    final dir = _resolveWorkingDir(context.read<ProjectProvider>());
    _lastWorkingDir = dir;

    final cmd = _shellCommand();
    _terminal.write(
        '\x1b[90m[starting ${cmd.executable} in $dir]\x1b[0m\r\n');

    Pty pty;
    try {
      pty = Pty.start(
        cmd.executable,
        arguments: cmd.arguments,
        workingDirectory: dir,
        environment: Platform.environment,
        columns: _terminal.viewWidth,
        rows: _terminal.viewHeight,
      );
    } catch (e) {
      _terminal.write(
          '\x1b[31m[failed to start ${cmd.executable}: $e]\x1b[0m\r\n');
      setState(() => _alive = false);
      return;
    }

    pty.output
        .cast<List<int>>()
        .listen((data) =>
            _terminal.write(utf8.decode(data, allowMalformed: true)));

    pty.exitCode.then((code) {
      if (!mounted) return;
      _terminal.write(
          '\r\n\x1b[33m[shell exited (code $code) — click ↻ to restart]\x1b[0m\r\n');
      setState(() => _alive = false);
    });

    setState(() {
      _pty = pty;
      _alive = true;
    });

    _focusNode.requestFocus();
  }

  _Command _shellCommand() {
    if (Platform.isWindows) {
      final pwsh = Platform.environment['PROGRAMFILES'] != null
          ? '${Platform.environment['PROGRAMFILES']}\\PowerShell\\7\\pwsh.exe'
          : '';
      if (pwsh.isNotEmpty && File(pwsh).existsSync()) {
        return _Command(pwsh, const ['-NoLogo']);
      }
      return const _Command('powershell.exe', ['-NoLogo']);
    }
    final shell = Platform.environment['SHELL'] ?? '/bin/bash';
    return _Command(shell, const ['-l']);
  }

  @override
  void dispose() {
    _pty?.kill();
    _focusNode.dispose();
    _inputController.dispose();
    _inputFocusNode.dispose();
    super.dispose();
  }

  void _sendInput() {
    final text = _inputController.text;
    if (text.isEmpty) return;
    // Terminal Enter = CR (\r) — stty icrnl translates to NL on the PTY side.
    _pty?.write(utf8.encode('$text\r'));
    _inputController.clear();
    _inputFocusNode.requestFocus();
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return SizedBox(
      width: _width,
      child: Row(
        children: [
          MouseRegion(
            cursor: SystemMouseCursors.resizeLeftRight,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onHorizontalDragUpdate: (details) {
                setState(() {
                  _width = (_width - details.delta.dx)
                      .clamp(_minWidth, _maxWidth);
                });
              },
              child: Container(
                width: 6,
                color: colorScheme.outlineVariant.withValues(alpha: 0.4),
              ),
            ),
          ),
          Expanded(
            child: Column(
              children: [
                _Header(
                  alive: _alive,
                  workingDir: _lastWorkingDir,
                  onRestart: _spawn,
                ),
                Expanded(
                  child: TerminalView(
                    _terminal,
                    focusNode: _focusNode,
                    autofocus: true,
                    hardwareKeyboardOnly: true,
                    padding: const EdgeInsets.all(8),
                    textStyle: const TerminalStyle(
                      fontSize: 13,
                      fontFamily: 'Menlo, Consolas, monospace',
                    ),
                  ),
                ),
                _InputBar(
                  controller: _inputController,
                  focusNode: _inputFocusNode,
                  onSend: _sendInput,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Header extends StatelessWidget {
  final bool alive;
  final String? workingDir;
  final VoidCallback onRestart;

  const _Header({
    required this.alive,
    required this.workingDir,
    required this.onRestart,
  });

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final dirLabel = workingDir != null
        ? workingDir!.split(Platform.pathSeparator).last
        : '—';

    return Container(
      height: 36,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainerHighest.withValues(alpha: 0.5),
        border: Border(
          bottom: BorderSide(color: colorScheme.outlineVariant),
        ),
      ),
      child: Row(
        children: [
          Icon(
            alive ? Icons.circle : Icons.circle_outlined,
            size: 8,
            color: alive ? const Color(0xFF10B981) : colorScheme.outline,
          ),
          const SizedBox(width: 8),
          Text(
            'terminal',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: colorScheme.onSurface,
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              dirLabel,
              style: TextStyle(
                fontSize: 11,
                color: colorScheme.onSurfaceVariant,
                fontFamily: 'Menlo, Consolas, monospace',
              ),
              overflow: TextOverflow.ellipsis,
            ),
          ),
          IconButton(
            icon: const Icon(Icons.refresh, size: 16),
            tooltip: 'Restart terminal',
            onPressed: onRestart,
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
          ),
        ],
      ),
    );
  }
}

class _InputBar extends StatelessWidget {
  final TextEditingController controller;
  final FocusNode focusNode;
  final VoidCallback onSend;

  const _InputBar({
    required this.controller,
    required this.focusNode,
    required this.onSend,
  });

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainerHighest.withValues(alpha: 0.3),
        border: Border(
          top: BorderSide(color: colorScheme.outlineVariant),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Expanded(
            child: TextField(
              controller: controller,
              focusNode: focusNode,
              maxLines: 4,
              minLines: 1,
              textInputAction: TextInputAction.send,
              onSubmitted: (_) => onSend(),
              style: const TextStyle(fontSize: 13),
              decoration: InputDecoration(
                hintText: 'Gõ tiếng Việt rồi Enter để gửi…',
                hintStyle: TextStyle(
                  fontSize: 12,
                  color: colorScheme.onSurfaceVariant.withValues(alpha: 0.6),
                ),
                isDense: true,
                contentPadding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(6),
                  borderSide: BorderSide(color: colorScheme.outlineVariant),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(6),
                  borderSide: BorderSide(color: colorScheme.outlineVariant),
                ),
              ),
            ),
          ),
          const SizedBox(width: 6),
          IconButton(
            icon: const Icon(Icons.send, size: 18),
            tooltip: 'Send to terminal (Enter)',
            onPressed: onSend,
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
          ),
        ],
      ),
    );
  }
}

class _Command {
  final String executable;
  final List<String> arguments;
  const _Command(this.executable, this.arguments);
}
