import 'package:flutter/material.dart';
import '../models/task.dart';
import '../models/resource.dart';
import '../models/days_off.dart';

enum ChartMode { gantt, teamPlanner }

class ChartPainter extends CustomPainter {
  final ChartMode mode;
  final List<Task> tasks;
  final List<Resource> members; // ResourceType.member only
  final Map<String, DaysOff> daysOff; // resourceId → DaysOff
  final DateTime windowStart;
  final DateTime windowEnd;
  final double scrollX;
  final double scrollY;
  final double dayWidth;
  final double rowHeight;
  final double headerHeight;
  final double labelWidth;
  final DateTime today;

  static const Color _weekendColor = Color(0xFFE8EDF5);
  static const Color _dayOffColor = Color(0xFFB8C8E8);
  static const Color _todayColor = Color(0xFFFFF3E0);
  static const Color _gridLineColor = Color(0xFFE0E0E0);
  static const Color _headerBg = Color(0xFFF5F5F5);
  static const Color _taskBarColor = Color(0xFF4F8EF7);
  static const Color _milestoneColor = Color(0xFFFFAB00);

  const ChartPainter({
    required this.mode,
    required this.tasks,
    required this.members,
    required this.daysOff,
    required this.windowStart,
    required this.windowEnd,
    required this.scrollX,
    required this.scrollY,
    required this.today,
    this.dayWidth = 32.0,
    this.rowHeight = 36.0,
    this.headerHeight = 48.0,
    this.labelWidth = 120.0,
  });

  int get totalDays => windowEnd.difference(windowStart).inDays + 1;
  int get totalRows => mode == ChartMode.gantt ? tasks.length : members.length;
  double get totalContentWidth => totalDays * dayWidth;
  double get totalContentHeight => totalRows * rowHeight;

  /// Returns 0-based column index for [date], or null if outside window.
  static int? dayIndexForDate(DateTime date, DateTime windowStart, DateTime windowEnd) {
    final d = DateTime(date.year, date.month, date.day);
    final s = DateTime(windowStart.year, windowStart.month, windowStart.day);
    final e = DateTime(windowEnd.year, windowEnd.month, windowEnd.day);
    if (d.isBefore(s) || d.isAfter(e)) return null;
    return d.difference(s).inDays;
  }

  static bool isWeekend(DateTime date) =>
      date.weekday == DateTime.saturday || date.weekday == DateTime.sunday;

  @override
  void paint(Canvas canvas, Size size) {
    _paintGrid(canvas, size);
    _paintHeader(canvas, size);
    _paintLabels(canvas, size);
    if (mode == ChartMode.gantt) {
      _paintGanttBars(canvas, size);
    } else {
      _paintTeamPlannerChips(canvas, size);
    }
  }

  void _paintGrid(Canvas canvas, Size size) {
    canvas.save();
    canvas.clipRect(Rect.fromLTWH(
        labelWidth, headerHeight, size.width - labelWidth, size.height - headerHeight));

    final bgPaint = Paint();
    for (int col = 0; col < totalDays; col++) {
      final date = windowStart.add(Duration(days: col));
      final x = labelWidth + col * dayWidth - scrollX;
      if (x + dayWidth < labelWidth || x > size.width) continue;
      if (isWeekend(date)) {
        bgPaint.color = _weekendColor;
      } else if (_isToday(date)) {
        bgPaint.color = _todayColor;
      } else {
        bgPaint.color = Colors.white;
      }
      canvas.drawRect(
          Rect.fromLTWH(x, headerHeight, dayWidth, totalContentHeight - scrollY), bgPaint);
    }

    final linePaint = Paint()..color = _gridLineColor..strokeWidth = 1;
    for (int row = 0; row <= totalRows; row++) {
      final y = headerHeight + row * rowHeight - scrollY;
      if (y < headerHeight || y > size.height) continue;
      canvas.drawLine(Offset(labelWidth, y), Offset(size.width, y), linePaint);
    }
    for (int col = 0; col <= totalDays; col++) {
      final x = labelWidth + col * dayWidth - scrollX;
      if (x < labelWidth || x > size.width) continue;
      canvas.drawLine(Offset(x, headerHeight), Offset(x, size.height), linePaint);
    }
    canvas.restore();
  }

  bool _isToday(DateTime date) =>
      date.year == today.year && date.month == today.month && date.day == today.day;

  void _paintDayOffCells(Canvas canvas, String? resourceId, int rowIndex) {
    if (resourceId == null) return;
    final off = daysOff[resourceId];
    if (off == null) return;
    final paint = Paint()..color = _dayOffColor;
    for (final date in off.datesInRange(windowStart, windowEnd)) {
      final col = dayIndexForDate(date, windowStart, windowEnd);
      if (col == null) continue;
      final x = labelWidth + col * dayWidth - scrollX;
      final y = headerHeight + rowIndex * rowHeight - scrollY;
      canvas.drawRect(Rect.fromLTWH(x, y, dayWidth, rowHeight), paint);
    }
  }

  void _paintHeader(Canvas canvas, Size size) {
    final headerBg = Paint()..color = _headerBg;
    canvas.drawRect(Rect.fromLTWH(0, 0, size.width, headerHeight), headerBg);

    const weekDays = ['M', 'T', 'W', 'T', 'F', 'S', 'S'];
    const dayStyle = TextStyle(fontSize: 10, color: Colors.black87, fontWeight: FontWeight.w500);
    const dateStyle = TextStyle(fontSize: 10, color: Colors.black54);

    for (int col = 0; col < totalDays; col++) {
      final date = windowStart.add(Duration(days: col));
      final x = labelWidth + col * dayWidth - scrollX;
      if (x + dayWidth < labelWidth || x > size.width) continue;
      _drawText(canvas, weekDays[date.weekday - 1], dayStyle,
          Offset(x + dayWidth / 2, headerHeight / 2 - 8), textAlign: TextAlign.center);
      _drawText(canvas, '${date.day}', dateStyle,
          Offset(x + dayWidth / 2, headerHeight / 2 + 6), textAlign: TextAlign.center);
    }

    canvas.drawRect(Rect.fromLTWH(0, 0, labelWidth, headerHeight), headerBg);
    final borderPaint = Paint()..color = _gridLineColor..strokeWidth = 1;
    canvas.drawLine(Offset(0, headerHeight), Offset(size.width, headerHeight), borderPaint);
    canvas.drawLine(Offset(labelWidth, 0), Offset(labelWidth, size.height), borderPaint);
  }

  void _paintLabels(Canvas canvas, Size size) {
    final labelBg = Paint()..color = const Color(0xFFFAFAFA);
    canvas.drawRect(
        Rect.fromLTWH(0, headerHeight, labelWidth, size.height - headerHeight), labelBg);

    const labelStyle = TextStyle(fontSize: 11, color: Colors.black87);
    final rows = mode == ChartMode.gantt
        ? tasks.map((t) => t.name).toList()
        : members.map((r) => r.name).toList();

    for (int i = 0; i < rows.length; i++) {
      final y = headerHeight + i * rowHeight - scrollY;
      if (y + rowHeight < headerHeight || y > size.height) continue;
      _drawText(canvas, rows[i], labelStyle, Offset(8, y + rowHeight / 2),
          maxWidth: labelWidth - 12);
    }
  }

  void _paintGanttBars(Canvas canvas, Size size) {
    canvas.save();
    canvas.clipRect(Rect.fromLTWH(
        labelWidth, headerHeight, size.width - labelWidth, size.height - headerHeight));

    final barPaint = Paint()..color = _taskBarColor;
    final milestonePaint = Paint()..color = _milestoneColor;

    for (int i = 0; i < tasks.length; i++) {
      final task = tasks[i];
      final y = headerHeight + i * rowHeight - scrollY;
      if (y + rowHeight < headerHeight || y > size.height) continue;

      _paintDayOffCells(canvas, task.resourceId, i);

      if (task.startDate == null || task.finishDate == null) continue;
      final startCol = dayIndexForDate(task.startDate!, windowStart, windowEnd);
      final endCol = dayIndexForDate(task.finishDate!, windowStart, windowEnd);
      final visStart = startCol ?? 0;
      final visEnd = endCol ?? (totalDays - 1);
      final x = labelWidth + visStart * dayWidth - scrollX;
      final w = (visEnd - visStart + 1) * dayWidth;

      if (task.isMilestone) {
        final cx = labelWidth + visStart * dayWidth + dayWidth / 2 - scrollX;
        final cy = y + rowHeight / 2;
        final path = Path()
          ..moveTo(cx, cy - 7)
          ..lineTo(cx + 7, cy)
          ..lineTo(cx, cy + 7)
          ..lineTo(cx - 7, cy)
          ..close();
        canvas.drawPath(path, milestonePaint);
      } else {
        final barY = y + rowHeight * 0.2;
        final barH = rowHeight * 0.6;
        final rrect = RRect.fromRectAndRadius(
            Rect.fromLTWH(x + 2, barY, w - 4, barH), const Radius.circular(3));
        canvas.drawRRect(rrect, barPaint);
        _drawText(canvas, task.name,
            const TextStyle(fontSize: 9, color: Colors.white, fontWeight: FontWeight.w500),
            Offset(x + 6, barY + barH / 2), maxWidth: w - 8);
      }
    }
    canvas.restore();
  }

  void _paintTeamPlannerChips(Canvas canvas, Size size) {
    canvas.save();
    canvas.clipRect(Rect.fromLTWH(
        labelWidth, headerHeight, size.width - labelWidth, size.height - headerHeight));

    final chipPaint = Paint()..color = _taskBarColor;

    for (int i = 0; i < members.length; i++) {
      final member = members[i];
      final y = headerHeight + i * rowHeight - scrollY;
      if (y + rowHeight < headerHeight || y > size.height) continue;

      _paintDayOffCells(canvas, member.id, i);

      final memberTasks = tasks.where((t) => t.resourceId == member.id).toList();
      double chipY = y + 3;
      for (final task in memberTasks) {
        if (task.startDate == null || task.finishDate == null) continue;
        final startCol = dayIndexForDate(task.startDate!, windowStart, windowEnd);
        final endCol = dayIndexForDate(task.finishDate!, windowStart, windowEnd);
        final visStart = startCol ?? 0;
        final visEnd = endCol ?? (totalDays - 1);
        final x = labelWidth + visStart * dayWidth - scrollX;
        final w = (visEnd - visStart + 1) * dayWidth;
        const chipH = 14.0;
        if (chipY + chipH > y + rowHeight - 3) break;
        final rrect = RRect.fromRectAndRadius(
            Rect.fromLTWH(x + 1, chipY, w - 2, chipH), const Radius.circular(2));
        canvas.drawRRect(rrect, chipPaint);
        _drawText(canvas, task.name,
            const TextStyle(fontSize: 8, color: Colors.white),
            Offset(x + 3, chipY + chipH / 2), maxWidth: w - 6);
        chipY += chipH + 2;
      }
    }
    canvas.restore();
  }

  void _drawText(Canvas canvas, String text, TextStyle style, Offset position,
      {TextAlign textAlign = TextAlign.left, double maxWidth = 200}) {
    final tp = TextPainter(
      text: TextSpan(text: text, style: style),
      textDirection: TextDirection.ltr,
      textAlign: textAlign,
      maxLines: 1,
      ellipsis: '…',
    )..layout(maxWidth: maxWidth);
    final dx = textAlign == TextAlign.center ? position.dx - tp.width / 2 : position.dx;
    tp.paint(canvas, Offset(dx, position.dy - tp.height / 2));
  }

  @override
  bool shouldRepaint(ChartPainter old) =>
      old.scrollX != scrollX ||
      old.scrollY != scrollY ||
      old.tasks != tasks ||
      old.members != members ||
      old.windowStart != windowStart ||
      old.windowEnd != windowEnd;
}
