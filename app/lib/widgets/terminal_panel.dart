import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_pty/flutter_pty.dart';
import 'package:xterm/xterm.dart';

/// Embedded terminal that spawns the `claude` CLI in the project root.
///
/// Auth is the user's responsibility — log in via `/login` inside the terminal
/// (or via any external shell; credentials are shared).
///
/// Project context flows through the MCP server's shared-state file, which
/// [CurrentProjectSink] keeps up-to-date. The terminal session itself does not
/// restart when the user switches projects.
class TerminalPanel extends StatefulWidget {
  const TerminalPanel({super.key});

  @override
  State<TerminalPanel> createState() => _TerminalPanelState();
}

class _TerminalPanelState extends State<TerminalPanel> {
  late final Terminal _terminal;
  Pty? _pty;

  @override
  void initState() {
    super.initState();
    _terminal = Terminal(maxLines: 10000);
    _startPty();
  }

  void _startPty() {
    final shell = _claudeCommand();
    final workingDir = _projectRoot();

    final pty = Pty.start(
      shell.executable,
      arguments: shell.arguments,
      workingDirectory: workingDir,
      environment: Platform.environment,
      columns: _terminal.viewWidth,
      rows: _terminal.viewHeight,
    );

    pty.output
        .cast<List<int>>()
        .listen((data) =>
            _terminal.write(utf8.decode(data, allowMalformed: true)));

    pty.exitCode.then((code) {
      _terminal.write('\r\n[claude exited with code $code]\r\n');
    });

    _terminal.onOutput = (data) => pty.write(utf8.encode(data));
    _terminal.onResize = (w, h, _, _) => pty.resize(h, w);

    _pty = pty;
  }

  /// Resolve how to launch the `claude` CLI per platform.
  /// On Windows, `claude` ships as a .cmd shim which needs cmd.exe to execute.
  _Command _claudeCommand() {
    if (Platform.isWindows) {
      return const _Command('cmd.exe', ['/c', 'claude']);
    }
    return const _Command('claude', []);
  }

  String _projectRoot() {
    return Platform.isWindows
        ? (Platform.environment['USERPROFILE'] ?? Directory.current.path)
        : (Platform.environment['HOME'] ?? Directory.current.path);
  }

  @override
  void dispose() {
    _pty?.kill();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 420,
      decoration: BoxDecoration(
        border: Border(
          left: BorderSide(
            color: Theme.of(context).colorScheme.outlineVariant,
          ),
        ),
      ),
      child: TerminalView(
        _terminal,
        padding: const EdgeInsets.all(8),
        textStyle: const TerminalStyle(
          fontSize: 13,
          fontFamily: 'Menlo, Consolas, monospace',
        ),
      ),
    );
  }
}

class _Command {
  final String executable;
  final List<String> arguments;
  const _Command(this.executable, this.arguments);
}
