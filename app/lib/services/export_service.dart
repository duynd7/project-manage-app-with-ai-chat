import '../models/task.dart';
import '../models/resource.dart';

class ExportService {
  /// Escapes HTML special characters to prevent XSS.
  static String _esc(String text) => text
      .replaceAll('&', '&amp;')
      .replaceAll('<', '&lt;')
      .replaceAll('>', '&gt;')
      .replaceAll('"', '&quot;')
      .replaceAll("'", '&#39;');

  static const _css = '''
    body { font-family: Arial, sans-serif; font-size: 12px; margin: 20px; }
    h1 { font-size: 16px; margin-bottom: 4px; }
    .subtitle { color: #666; font-size: 11px; margin-bottom: 16px; }
    table { border-collapse: collapse; width: 100%; margin-bottom: 24px; }
    th { background: #f0f0f0; padding: 6px 8px; text-align: left;
         border: 1px solid #ccc; font-size: 11px; }
    td { padding: 5px 8px; border: 1px solid #e0e0e0; font-size: 11px; }
    tr:nth-child(even) { background: #fafafa; }
    h2 { font-size: 13px; margin: 16px 0 6px; color: #333; }
    @media print { body { margin: 10px; } }
  ''';

  static String _wrap(String title, String body) => '''
<!DOCTYPE html>
<html lang="en">
<head>
  <meta charset="UTF-8">
  <title>$title</title>
  <style>$_css</style>
</head>
<body>
$body
</body>
</html>''';

  static String _fmt(DateTime? d) =>
      d == null ? '-' : '${d.day}/${d.month}/${d.year}';

  /// Builds an HTML task list grouped by member (excludes backup resources).
  static String buildTaskListHtml({
    required String projectName,
    required DateTime windowStart,
    required DateTime windowEnd,
    required List<Task> tasks,
    required List<Resource> members,
  }) {
    final buf = StringBuffer();
    buf.writeln('<h1>${_esc(projectName)} — Task List</h1>');
    buf.writeln('<div class="subtitle">Period: '
        '${_fmt(windowStart)} – ${_fmt(windowEnd)}</div>');

    final actualMembers = members.where((r) => r.isMember).toList();
    if (actualMembers.isEmpty) {
      buf.writeln('<table>');
      buf.writeln(
          '<tr><th>Task</th><th>Start</th><th>Finish</th>'
          '<th>Duration</th><th>% Done</th></tr>');
      buf.writeln(
          '<tr><td colspan="5" style="color:#999">No members found.</td></tr>');
      buf.writeln('</table>');
    }

    for (final member in actualMembers) {
      final memberTasks = tasks
          .where((t) => t.resourceId == member.id)
          .toList()
        ..sort((a, b) => (a.startDate ?? DateTime(9999))
            .compareTo(b.startDate ?? DateTime(9999)));
      buf.writeln('<h2>${_esc(member.name)}</h2>');
      buf.writeln('<table>');
      buf.writeln(
          '<tr><th>Task</th><th>Start</th><th>Finish</th>'
          '<th>Duration</th><th>% Done</th></tr>');
      if (memberTasks.isEmpty) {
        buf.writeln(
            '<tr><td colspan="5" style="color:#999">No tasks in this period</td></tr>');
      }
      for (final t in memberTasks) {
        buf.writeln('<tr>'
            '<td>${_esc(t.name)}</td>'
            '<td>${_fmt(t.startDate)}</td>'
            '<td>${_fmt(t.finishDate)}</td>'
            '<td>${t.durationDays}d</td>'
            '<td>${t.percentComplete ?? 0}%</td>'
            '</tr>');
      }
      buf.writeln('</table>');
    }

    return _wrap('${_esc(projectName)} — Task List', buf.toString());
  }

  /// Builds a simple HTML Gantt-style table for the filtered window.
  static String buildGanttHtml({
    required String projectName,
    required DateTime windowStart,
    required DateTime windowEnd,
    required List<Task> tasks,
    required List<Resource> members,
  }) {
    final totalDays = windowEnd.difference(windowStart).inDays + 1;
    final memberMap = {for (final r in members) r.id: r.name};

    final buf = StringBuffer();
    buf.writeln('<h1>${_esc(projectName)} — Gantt Chart</h1>');
    buf.writeln('<div class="subtitle">Period: '
        '${_fmt(windowStart)} – ${_fmt(windowEnd)}</div>');
    buf.writeln('<table>');

    // Header row
    buf.write('<tr><th>Task</th><th>Who</th>');
    for (int i = 0; i < totalDays; i++) {
      final d = windowStart.add(Duration(days: i));
      final isWeekend =
          d.weekday == DateTime.saturday || d.weekday == DateTime.sunday;
      final style =
          isWeekend ? ' style="background:#e8edf5;color:#888"' : '';
      buf.write('<th$style>${d.day}</th>');
    }
    buf.writeln('</tr>');

    // Task rows
    for (final task in tasks) {
      buf.write('<tr>');
      buf.write('<td>${_esc(task.name)}</td>');
      buf.write('<td>${_esc(memberMap[task.resourceId] ?? '-')}</td>');
      for (int i = 0; i < totalDays; i++) {
        final d = windowStart.add(Duration(days: i));
        final inTask = task.startDate != null &&
            task.finishDate != null &&
            !d.isBefore(task.startDate!) &&
            !d.isAfter(task.finishDate!);
        final isWeekend =
            d.weekday == DateTime.saturday || d.weekday == DateTime.sunday;
        if (inTask) {
          buf.write('<td style="background:#4f8ef7"></td>');
        } else if (isWeekend) {
          buf.write('<td style="background:#e8edf5"></td>');
        } else {
          buf.write('<td></td>');
        }
      }
      buf.writeln('</tr>');
    }

    buf.writeln('</table>');
    return _wrap('${_esc(projectName)} — Gantt', buf.toString());
  }

  /// Builds a Team Planner HTML table.
  static String buildTeamPlannerHtml({
    required String projectName,
    required DateTime windowStart,
    required DateTime windowEnd,
    required List<Task> tasks,
    required List<Resource> members,
  }) {
    final totalDays = windowEnd.difference(windowStart).inDays + 1;
    final actualMembers = members.where((r) => r.isMember).toList();

    final buf = StringBuffer();
    buf.writeln('<h1>${_esc(projectName)} — Team Planner</h1>');
    buf.writeln('<div class="subtitle">Period: '
        '${_fmt(windowStart)} – ${_fmt(windowEnd)}</div>');
    buf.writeln('<table>');

    // Header
    buf.write('<tr><th>Member</th>');
    for (int i = 0; i < totalDays; i++) {
      final d = windowStart.add(Duration(days: i));
      final isWeekend =
          d.weekday == DateTime.saturday || d.weekday == DateTime.sunday;
      final style =
          isWeekend ? ' style="background:#e8edf5;color:#888"' : '';
      buf.write('<th$style>${d.day}</th>');
    }
    buf.writeln('</tr>');

    // Member rows
    for (final member in actualMembers) {
      final memberTasks = tasks
          .where((t) => t.resourceId == member.id)
          .toList()
        ..sort((a, b) => (a.startDate ?? DateTime(9999))
            .compareTo(b.startDate ?? DateTime(9999)));
      buf.write('<tr><td>${_esc(member.name)}</td>');
      for (int i = 0; i < totalDays; i++) {
        final d = windowStart.add(Duration(days: i));
        final dayTasks = memberTasks.where((t) =>
            t.startDate != null &&
            t.finishDate != null &&
            !d.isBefore(t.startDate!) &&
            !d.isAfter(t.finishDate!)).toList();
        final isWeekend =
            d.weekday == DateTime.saturday || d.weekday == DateTime.sunday;
        if (dayTasks.isNotEmpty) {
          final names = dayTasks.map((t) => _esc(t.name)).join(', ');
          buf.write(
              '<td style="background:#4f8ef7;color:white;font-size:9px">'
              '$names</td>');
        } else if (isWeekend) {
          buf.write('<td style="background:#e8edf5"></td>');
        } else {
          buf.write('<td></td>');
        }
      }
      buf.writeln('</tr>');
    }

    buf.writeln('</table>');
    return _wrap('${_esc(projectName)} — Team Planner', buf.toString());
  }
}
