import 'dart:io';

/// Writes the current open project's XML path to a shared state file that
/// the MCP server reads on every tool call. Lets the terminal keep running
/// while the user switches projects — Claude always sees the live path.
class CurrentProjectSink {
  static String get stateFilePath {
    final home = Platform.isWindows
        ? (Platform.environment['USERPROFILE'] ?? '')
        : (Platform.environment['HOME'] ?? '');
    return Platform.isWindows
        ? '$home\\.config\\project_manage\\current_project.txt'
        : '$home/.config/project_manage/current_project.txt';
  }

  static Future<void> write(String? xmlPath) async {
    final file = File(stateFilePath);
    await file.parent.create(recursive: true);
    await file.writeAsString(xmlPath ?? '');
  }
}
