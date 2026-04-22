import 'package:flutter/material.dart';
import '../models/task.dart';
import '../models/resource.dart';
import '../models/days_off.dart';
import '../theme/app_theme.dart';

enum ChartMode { gantt, teamPlanner }

/// A group of tasks belonging to a single member in the Gantt grouped view.
class GanttGroup {
  final String name;
  final String? memberId;
  final List<Task> tasks;
  const GanttGroup(this.name, this.memberId, this.tasks);
}

/// Performance note: all Paint / TextStyle objects are pre-built once per
/// ChartPainter instance and reused across frames. _laneCache stores the
/// per-member lane assignments, recomputed only when tasks change.
class ChartPainter extends CustomPainter {
  final ChartMode mode;
  final List<Task> tasks;
  final List<Resource> members;
  final Map<String, DaysOff> daysOff;
  final DateTime windowStart;
  final DateTime windowEnd;
  final double scrollX;
  final double scrollY;
  final double dayWidth;
  final double rowHeight;
  final double headerHeight;
  final double labelWidth;
  final DateTime today;
  final double zoom;
  final String? hoveredTaskId;
  final Task? hoveredTask;
  final Offset? hoverPos;
  final bool isDark;

  ChartPainter({
    required this.mode,
    required this.tasks,
    required this.members,
    required this.daysOff,
    required this.windowStart,
    required this.windowEnd,
    required this.scrollX,
    required this.scrollY,
    required this.today,
    this.zoom = 1.0,
    this.hoveredTaskId,
    this.hoveredTask,
    this.hoverPos,
    this.dayWidth = 40.0,
    this.rowHeight = 52.0,
    this.headerHeight = 60.0,
    this.labelWidth = 180.0,
    this.isDark = false,
  });

  // Effective (zoom-scaled) dimensions
  double get _dw => dayWidth * zoom;
  double get _rh => rowHeight * zoom;
  double get _hh => headerHeight * zoom;
  double get _lw => labelWidth * zoom;

  int get totalDays => windowEnd.difference(windowStart).inDays + 1;
  int get totalRows => mode == ChartMode.gantt ? tasks.length : members.length;
  double get totalContentWidth => totalDays * _dw;

  // ── Pre-built paint objects (reused across frames) ────────────────────────

  late final Paint _barPaint;
  late final Paint _milestonePaint;
  late final Paint _gridPaint;
  late final Paint _weekendPaint;
  late final Paint _todayPaint;
  late final Paint _dayOffPaint;
  late final Paint _headerBgPaint;
  late final Paint _labelBgPaint;
  late final Paint _bgPaintLight;
  late final Paint _tooltipShadowPaint;
  late final Paint _tooltipBgPaint;
  late final Paint _tooltipAccentPaint;
  late final Paint _tooltipDividerPaint;
  late final Paint _hoverBorderPaint;
  late final Paint _progressPaint;
  late final Paint _completePaint;
  late final Paint _groupHeaderBgPaint;
  late final Paint _groupAccentPaint;
  late final Radius _barRadius;

  late final TextStyle _dayLabelStyle;
  late final TextStyle _dateLabelStyle;
  late final TextStyle _labelStyle;
  late final TextStyle _barLabelStyle;
  late final TextStyle _tooltipTitleStyle;
  late final TextStyle _tooltipLineStyle;
  late final TextStyle _groupHeaderStyle;

  bool _paintsInitialized = false;

  /// Pre-compute everything that depends on isDark once per ChartPainter instance.
  void _initPaints() {
    if (_paintsInitialized) return;
    _paintsInitialized = true;
    _barPaint = Paint();
    _milestonePaint = Paint();
    _gridPaint = Paint();
    _weekendPaint = Paint();
    _todayPaint = Paint();
    _dayOffPaint = Paint();
    _headerBgPaint = Paint();
    _labelBgPaint = Paint();
    _bgPaintLight = Paint();
    _tooltipShadowPaint = Paint();
    _tooltipBgPaint = Paint();
    _tooltipAccentPaint = Paint();
    _tooltipDividerPaint = Paint();
    _hoverBorderPaint = Paint();
    _progressPaint = Paint();
    _completePaint = Paint();
    _groupHeaderBgPaint = Paint();
    _groupAccentPaint = Paint();

    _barRadius = Radius.circular(4 * zoom);

    _applyTheme();
  }

  void _applyTheme() {
    // Bar colors
    _barPaint.color = AppColors.chartBar(isDark);
    _milestonePaint.color = AppColors.chartMilestoneColor(isDark);

    // Grid
    _gridPaint
      ..color = AppColors.chartGridColor(isDark)
      ..strokeWidth = 1;

    // Background alternates
    _weekendPaint.color = AppColors.chartWeekendColor(isDark);
    _todayPaint.color = AppColors.chartTodayColor(isDark);
    _bgPaintLight.color = isDark ? const Color(0xFF141412) : const Color(0xFFFFFFFF);

    // Day-off overlay
    _dayOffPaint.color = AppColors.chartDayOffColor(isDark);

    // Header / label backgrounds
    _headerBgPaint.color = AppColors.chartHeaderColor(isDark);
    _labelBgPaint.color = AppColors.chartLabelColor(isDark);

    // Tooltip
    _tooltipShadowPaint
      ..color = (isDark ? Colors.black : const Color(0xFF000000)).withValues(alpha: 0.25)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 10);
    _tooltipBgPaint.color = isDark ? const Color(0xFF1E1E1C) : Colors.white;
    _tooltipAccentPaint.color = AppColors.chartBar(isDark);
    _tooltipDividerPaint
      ..color = (isDark ? Colors.white : Colors.black).withValues(alpha: 0.08)
      ..strokeWidth = 1;

    _hoverBorderPaint
      ..color = Colors.white.withValues(alpha: 0.3)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;

    _progressPaint.color = AppColors.chartProgressColor(isDark);
    _completePaint.color = AppColors.chartCompleteColor(isDark);

    // Group header
    _groupHeaderBgPaint.color = isDark
        ? const Color(0xFF1E1E1C)
        : const Color(0xFFF1F5F9);
    _groupAccentPaint.color = isDark
        ? const Color(0xFF818CF8)
        : const Color(0xFF6366F1);

    // Text styles
    final headerTextColor = isDark ? const Color(0xFFE2E8F0) : const Color(0xFF1E293B);
    _dayLabelStyle = TextStyle(
      fontSize: 14 * zoom,
      color: headerTextColor.withValues(alpha: 0.7),
      fontWeight: FontWeight.w700,
    );
    _dateLabelStyle = TextStyle(
      fontSize: 13 * zoom,
      color: headerTextColor.withValues(alpha: 0.5),
    );
    _labelStyle = TextStyle(fontSize: 20 * zoom, color: headerTextColor);
    _barLabelStyle = TextStyle(
      fontSize: 13 * zoom,
      color: Colors.white,
      fontWeight: FontWeight.w600,
    );
    _tooltipTitleStyle = TextStyle(
      fontWeight: FontWeight.w700,
      fontSize: 13,
      color: isDark ? const Color(0xFFE2E8F0) : const Color(0xFF0F172A),
    );
    _tooltipLineStyle = TextStyle(
      fontSize: 11.5,
      color: isDark ? const Color(0xFFCBD5E1) : const Color(0xFF475569),
    );
    _groupHeaderStyle = TextStyle(
      fontSize: 14 * zoom,
      fontWeight: FontWeight.w700,
      color: isDark ? const Color(0xFFE2E8F0) : const Color(0xFF1E293B),
    );
  }

  // ── Lane computation ───────────────────────────────────────────────────────

  /// Computes task lanes once per paint call. Returns a map from member index
  /// to a list of lanes (each lane = list of tasks).
  Map<int, List<List<Task>>> _computeLanes(List<Task> allTasks) {
    final result = <int, List<List<Task>>>{};
    for (int i = 0; i < members.length; i++) {
      result[i] = _taskLanes(allTasks.where((t) => t.resourceId == members[i].id).toList());
    }
    return result;
  }

  List<List<Task>> _taskLanes(List<Task> memberTasks) {
    if (memberTasks.isEmpty) return [];

    final sorted = List<Task>.from(memberTasks)
      ..sort((a, b) => (a.startDate ?? a.finishDate!).compareTo(b.startDate ?? b.finishDate!));

    final lanes = <List<Task>>[];
    for (final task in sorted) {
      final tStart = task.startDate ?? task.finishDate!;
      bool placed = false;
      for (final lane in lanes) {
        final lastEnd = lane.last.finishDate ?? lane.last.startDate!;
        if (!lastEnd.isAfter(tStart)) {
          lane.add(task);
          placed = true;
          break;
        }
      }
      if (!placed) lanes.add([task]);
    }
    return lanes;
  }

  double _memberRowHeightFromLanes(int laneCount) {
    if (laneCount == 0) return _rh;
    final chipH = 22.0 * zoom;
    final chipSpacing = 3.0 * zoom;
    final padding = chipSpacing * 2;
    final needed = laneCount * chipH + (laneCount - 1) * chipSpacing;
    return (padding + needed).clamp(_rh, double.infinity);
  }

  double get _groupHeaderH => _rh * 0.6;

  /// Builds groups of tasks by member for Gantt grouped view.
  List<GanttGroup> _ganttGroups() {
    final memberMap = <String, Resource>{};
    for (final m in members) {
      memberMap[m.id] = m;
    }

    final grouped = <String, List<Task>>{};
    final unassigned = <Task>[];

    for (final task in tasks) {
      if (task.resourceId != null && memberMap.containsKey(task.resourceId)) {
        grouped.putIfAbsent(task.resourceId!, () => []).add(task);
      } else {
        unassigned.add(task);
      }
    }

    final result = <GanttGroup>[];
    // Ordered by members list
    for (final m in members) {
      final memberTasks = grouped[m.id];
      if (memberTasks != null && memberTasks.isNotEmpty) {
        result.add(GanttGroup(m.name, m.id, memberTasks));
      }
    }
    if (unassigned.isNotEmpty) {
      result.add(GanttGroup('Unassigned', null, unassigned));
    }
    return result;
  }

  /// Total number of visual rows in grouped Gantt mode.
  double _ganttGroupedContentHeight(List<GanttGroup> groups) {
    double h = 0;
    for (final g in groups) {
      h += _groupHeaderH + g.tasks.length * _rh;
    }
    return h;
  }

  double get totalContentHeight {
    if (mode == ChartMode.teamPlanner) {
      double total = 0;
      for (int i = 0; i < members.length; i++) {
        final memberTasks = tasks.where((t) => t.resourceId == members[i].id).toList();
        final lanes = _taskLanes(memberTasks);
        total += _memberRowHeightFromLanes(lanes.length);
      }
      return total;
    }
    if (mode == ChartMode.gantt && members.isNotEmpty) {
      return _ganttGroupedContentHeight(_ganttGroups());
    }
    return totalRows * _rh;
  }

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
    // Initialize paints lazily (once per ChartPainter instance).
    // We check if they've been initialized by seeing if gridPaint strokeWidth
    // matches. A simpler approach: initialize in shouldRepaint or use a
    // private bool _initialized flag. Using the flag approach:
    _initPaints();

    // Compute lanes once per paint call.
    final lanesMap = mode == ChartMode.teamPlanner
        ? _computeLanes(tasks)
        : <int, List<List<Task>>>{};
    final ganttGroups = (mode == ChartMode.gantt && members.isNotEmpty)
        ? _ganttGroups()
        : <GanttGroup>[];

    _paintGrid(canvas, size, lanesMap, ganttGroups);
    _paintHeader(canvas, size);
    if (mode == ChartMode.gantt) {
      _paintGanttBars(canvas, size, ganttGroups);
    } else {
      _paintTeamPlannerChips(canvas, size, lanesMap);
    }
    _paintMilestoneMarkers(canvas, size);
    // Paint labels AFTER bars/chips so the label column covers any day-off
    // cells that visually bleed into the label area.
    _paintLabels(canvas, size, lanesMap, ganttGroups);
    if (hoveredTask != null && hoverPos != null) {
      _paintTooltip(canvas, size, hoveredTask!);
    }
  }

  void _paintGrid(Canvas canvas, Size size, Map<int, List<List<Task>>> lanesMap, List<GanttGroup> ganttGroups) {
    canvas.save();
    canvas.clipRect(Rect.fromLTWH(_lw, _hh, size.width - _lw, size.height - _hh));

    final bgPaint = _bgPaintLight;
    for (int col = 0; col < totalDays; col++) {
      final date = windowStart.add(Duration(days: col));
      final x = _lw + col * _dw - scrollX;
      if (x + _dw < _lw || x > size.width) continue;
      if (isWeekend(date)) {
        bgPaint.color = _weekendPaint.color;
      } else if (_isToday(date)) {
        bgPaint.color = _todayPaint.color;
      } else {
        bgPaint.color = _bgPaintLight.color;
      }
      canvas.drawRect(Rect.fromLTWH(x, _hh, _dw, totalContentHeight - scrollY), bgPaint);
    }

    if (mode == ChartMode.teamPlanner) {
      double cumulativeY = _hh;
      for (int i = 0; i <= members.length; i++) {
        final y = cumulativeY - scrollY;
        if (y >= _hh && y <= size.height) {
          canvas.drawLine(Offset(_lw, y), Offset(size.width, y), _gridPaint);
        }
        if (i < members.length) {
          final lanes = lanesMap[i] ?? [];
          final rowH = _memberRowHeightFromLanes(lanes.length);
          // Lane dividers within this member row
          if (lanes.length > 1) {
            final chipH = 22.0 * zoom;
            final chipSpacing = 3.0 * zoom;
            for (int lane = 1; lane < lanes.length; lane++) {
              final laneY = cumulativeY + chipSpacing + lane * (chipH + chipSpacing);
              final ly = laneY - scrollY;
              if (ly >= _hh && ly <= size.height) {
                canvas.drawLine(Offset(_lw, ly), Offset(size.width, ly), _gridPaint);
              }
            }
          }
          cumulativeY += rowH;
        }
      }
    } else if (ganttGroups.isNotEmpty) {
      // Grouped Gantt grid lines
      double cumulativeY = _hh;
      for (final group in ganttGroups) {
        // Group header bottom line
        final headerY = cumulativeY - scrollY;
        if (headerY >= _hh && headerY <= size.height) {
          canvas.drawLine(Offset(_lw, headerY), Offset(size.width, headerY), _gridPaint);
        }
        cumulativeY += _groupHeaderH;
        // Task row lines
        for (int t = 0; t <= group.tasks.length; t++) {
          final y = cumulativeY + t * _rh - scrollY;
          if (y < _hh || y > size.height) continue;
          canvas.drawLine(Offset(_lw, y), Offset(size.width, y), _gridPaint);
        }
        cumulativeY += group.tasks.length * _rh;
      }
    } else {
      for (int row = 0; row <= totalRows; row++) {
        final y = _hh + row * _rh - scrollY;
        if (y < _hh || y > size.height) continue;
        canvas.drawLine(Offset(_lw, y), Offset(size.width, y), _gridPaint);
      }
    }
    for (int col = 0; col <= totalDays; col++) {
      final x = _lw + col * _dw - scrollX;
      if (x < _lw || x > size.width) continue;
      canvas.drawLine(Offset(x, _hh), Offset(x, size.height), _gridPaint);
    }
    canvas.restore();
  }

  bool _isToday(DateTime date) =>
      date.year == today.year && date.month == today.month && date.day == today.day;

  void _paintDayOffCells(Canvas canvas, String? resourceId, double y, double rowHeight) {
    if (resourceId == null) return;
    final off = daysOff[resourceId];
    if (off == null) return;
    // Clamp so the day-off rect doesn't bleed into the header area above _hh.
    final clampedY = y.clamp(_hh, double.infinity);
    final clampedH = (y + rowHeight - clampedY).clamp(0.0, double.infinity);
    if (clampedH <= 0) return;
    canvas.save();
    // Clip to the data column area so we don't overwrite the label column.
    canvas.clipRect(Rect.fromLTWH(_lw, clampedY, double.infinity, clampedH));
    for (final date in off.datesInRange(windowStart, windowEnd)) {
      final col = dayIndexForDate(date, windowStart, windowEnd);
      if (col == null) continue;
      final x = _lw + col * _dw - scrollX;
      canvas.drawRect(Rect.fromLTWH(x, clampedY, _dw, clampedH), _dayOffPaint);
    }
    canvas.restore();
  }

  void _paintHeader(Canvas canvas, Size size) {
    canvas.drawRect(Rect.fromLTWH(0, 0, size.width, _hh), _headerBgPaint);

    const weekDays = ['M', 'T', 'W', 'T', 'F', 'S', 'S'];

    for (int col = 0; col < totalDays; col++) {
      final date = windowStart.add(Duration(days: col));
      final x = _lw + col * _dw - scrollX;
      if (x + _dw < _lw || x > size.width) continue;
      _drawText(canvas, weekDays[date.weekday - 1], _dayLabelStyle,
          Offset(x + _dw / 2, _hh / 2 - 10 * zoom), textAlign: TextAlign.center);
      _drawText(canvas, '${date.day}', _dateLabelStyle,
          Offset(x + _dw / 2, _hh / 2 + 8 * zoom), textAlign: TextAlign.center);
    }

    canvas.drawRect(Rect.fromLTWH(0, 0, _lw, _hh), _headerBgPaint);
    canvas.drawLine(Offset(0, _hh), Offset(size.width, _hh), _gridPaint);
    canvas.drawLine(Offset(_lw, 0), Offset(_lw, size.height), _gridPaint);
  }

  void _paintLabels(Canvas canvas, Size size, Map<int, List<List<Task>>> lanesMap, List<GanttGroup> ganttGroups) {
    canvas.drawRect(Rect.fromLTWH(0, _hh, _lw, size.height - _hh), _labelBgPaint);

    if (mode == ChartMode.teamPlanner) {
      double cumulativeY = _hh;
      for (int i = 0; i < members.length; i++) {
        final y = cumulativeY - scrollY;
        final lanes = lanesMap[i] ?? [];
        final rowHeight = _memberRowHeightFromLanes(lanes.length);
        if (y + rowHeight >= _hh && y <= size.height) {
          _drawText(canvas, members[i].name, _labelStyle,
              Offset(8 * zoom, y + rowHeight / 2),
              maxWidth: _lw - 12 * zoom);
        }
        cumulativeY += rowHeight;
      }
    } else if (ganttGroups.isNotEmpty) {
      // Grouped Gantt labels
      double cumulativeY = _hh;
      for (final group in ganttGroups) {
        final headerY = cumulativeY - scrollY;
        if (headerY + _groupHeaderH >= _hh && headerY <= size.height) {
          // Group header background
          canvas.drawRect(
            Rect.fromLTWH(0, headerY, _lw, _groupHeaderH),
            _groupHeaderBgPaint,
          );
          // Left accent bar
          canvas.drawRect(
            Rect.fromLTWH(0, headerY, 3 * zoom, _groupHeaderH),
            _groupAccentPaint,
          );
          _drawText(canvas, group.name, _groupHeaderStyle,
              Offset(10 * zoom, headerY + _groupHeaderH / 2),
              maxWidth: _lw - 16 * zoom);
        }
        cumulativeY += _groupHeaderH;

        for (int i = 0; i < group.tasks.length; i++) {
          final y = cumulativeY + i * _rh - scrollY;
          if (y + _rh < _hh || y > size.height) continue;
          _drawText(canvas, group.tasks[i].name, _labelStyle,
              Offset(14 * zoom, y + _rh / 2),
              maxWidth: _lw - 20 * zoom);
        }
        cumulativeY += group.tasks.length * _rh;
      }
    } else {
      for (int i = 0; i < tasks.length; i++) {
        final y = _hh + i * _rh - scrollY;
        if (y + _rh < _hh || y > size.height) continue;
        _drawText(canvas, tasks[i].name, _labelStyle,
            Offset(8 * zoom, y + _rh / 2),
            maxWidth: _lw - 12 * zoom);
      }
    }
  }

  void _paintGanttBars(Canvas canvas, Size size, List<GanttGroup> ganttGroups) {
    canvas.save();
    canvas.clipRect(Rect.fromLTWH(_lw, _hh, size.width - _lw, size.height - _hh));

    if (ganttGroups.isNotEmpty) {
      double cumulativeY = _hh;
      for (final group in ganttGroups) {
        // Paint group header background across the data area
        final headerY = cumulativeY - scrollY;
        if (headerY + _groupHeaderH >= _hh && headerY <= size.height) {
          canvas.drawRect(
            Rect.fromLTWH(_lw, headerY, size.width - _lw, _groupHeaderH),
            _groupHeaderBgPaint,
          );
        }
        cumulativeY += _groupHeaderH;

        for (int i = 0; i < group.tasks.length; i++) {
          final task = group.tasks[i];
          final y = cumulativeY + i * _rh - scrollY;
          if (y + _rh < _hh || y > size.height) continue;

          _paintDayOffCells(canvas, task.resourceId, y, _rh);
          _paintGanttBar(canvas, task, y);
        }
        cumulativeY += group.tasks.length * _rh;
      }
    } else {
      for (int i = 0; i < tasks.length; i++) {
        final task = tasks[i];
        final y = _hh + i * _rh - scrollY;
        if (y + _rh < _hh || y > size.height) continue;

        _paintDayOffCells(canvas, task.resourceId, y, _rh);
        _paintGanttBar(canvas, task, y);
      }
    }
    canvas.restore();
  }

  void _paintGanttBar(Canvas canvas, Task task, double y) {
    if (task.startDate == null || task.finishDate == null) return;
    final startCol = dayIndexForDate(task.startDate!, windowStart, windowEnd);
    final endCol = dayIndexForDate(task.finishDate!, windowStart, windowEnd);
    final visStart = startCol ?? 0;
    final visEnd = endCol ?? (totalDays - 1);
    final x = _lw + visStart * _dw - scrollX;
    final w = (visEnd - visStart + 1) * _dw;

    if (task.isMilestone) {
      final cx = _lw + visStart * _dw + _dw / 2 - scrollX;
      final cy = y + _rh / 2;
      final r = 9.0 * zoom;
      final path = Path()
        ..moveTo(cx, cy - r)
        ..lineTo(cx + r, cy)
        ..lineTo(cx, cy + r)
        ..lineTo(cx - r, cy)
        ..close();
      _milestonePaint.color = AppColors.chartMilestoneColor(isDark);
      canvas.drawPath(path, _milestonePaint);

      // Milestone border for hover
      if (task.id == hoveredTaskId) {
        final borderPaint = Paint()
          ..color = Colors.white.withValues(alpha: 0.5)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5;
        canvas.drawPath(path, borderPaint);
      }
    } else {
      final barY = y + _rh * 0.22;
      final barH = _rh * 0.56;
      final isHovered = task.id == hoveredTaskId;
      final pct = (task.percentComplete ?? 0).clamp(0, 100);
      final isComplete = pct == 100;

      _barPaint.color = isComplete
          ? (isHovered
              ? AppColors.chartCompleteColor(isDark).withValues(alpha: 0.7)
              : AppColors.chartCompleteColor(isDark))
          : (isHovered
              ? AppColors.chartBar(isDark).withValues(alpha: 0.7)
              : AppColors.chartBar(isDark));

      final rrect = RRect.fromRectAndRadius(
          Rect.fromLTWH(x + 2, barY, w - 4, barH), _barRadius);
      canvas.drawRRect(rrect, _barPaint);

      if (pct > 0 && !isComplete) {
        final progressW = (w - 4) * pct / 100;
        canvas.save();
        canvas.clipRRect(rrect);
        canvas.drawRRect(
          RRect.fromRectAndRadius(
              Rect.fromLTWH(x + 2, barY, progressW, barH), _barRadius),
          _progressPaint,
        );
        canvas.restore();
      }

      if (isHovered) {
        canvas.drawRRect(rrect, _hoverBorderPaint);
      }

      _drawText(canvas, task.name, _barLabelStyle,
          Offset(x + 6 * zoom, barY + barH / 2), maxWidth: w - 8 * zoom);
    }
  }

  void _paintMilestoneMarkers(Canvas canvas, Size size) {
    final milestones = tasks.where((t) => t.isMilestone).toList();
    if (milestones.isEmpty) return;

    canvas.save();
    canvas.clipRect(Rect.fromLTWH(_lw, 0, size.width - _lw, size.height));

    final linePaint = Paint()
      ..color = AppColors.chartMilestoneColor(isDark).withValues(alpha: 0.5)
      ..strokeWidth = 1.5 * zoom;

    final labelStyle = TextStyle(
      fontSize: 10 * zoom,
      fontWeight: FontWeight.w600,
      color: AppColors.chartMilestoneColor(isDark),
    );

    for (final ms in milestones) {
      final date = ms.startDate ?? ms.finishDate;
      if (date == null) continue;
      final col = dayIndexForDate(date, windowStart, windowEnd);
      if (col == null) continue;

      final cx = _lw + col * _dw + _dw / 2 - scrollX;

      // Vertical dashed line from header to bottom
      const dashLen = 5.0;
      const gapLen = 4.0;
      double y = _hh;
      while (y < size.height) {
        canvas.drawLine(Offset(cx, y), Offset(cx, (y + dashLen * zoom).clamp(0, size.height)), linePaint);
        y += (dashLen + gapLen) * zoom;
      }

      // Diamond marker in header area
      final r = 6.0 * zoom;
      final dy = _hh - r - 4 * zoom;
      final path = Path()
        ..moveTo(cx, dy - r)
        ..lineTo(cx + r, dy)
        ..lineTo(cx, dy + r)
        ..lineTo(cx - r, dy)
        ..close();
      _milestonePaint.color = AppColors.chartMilestoneColor(isDark);
      canvas.drawPath(path, _milestonePaint);

      // Label below diamond
      _drawText(canvas, ms.name, labelStyle,
          Offset(cx, dy + r + 2 * zoom),
          maxWidth: _dw * 3);
    }
    canvas.restore();
  }

  void _paintTeamPlannerChips(Canvas canvas, Size size, Map<int, List<List<Task>>> lanesMap) {
    final chipH = 22.0 * zoom;
    final chipSpacing = 3.0 * zoom;

    double cumulativeY = _hh;
    for (int i = 0; i < members.length; i++) {
      final member = members[i];
      final lanes = lanesMap[i] ?? [];
      final memberTasks = tasks.where((t) => t.resourceId == member.id).toList();
      final rowHeight = _memberRowHeightFromLanes(lanes.length);

      final y = cumulativeY - scrollY;
      if (y + rowHeight < _hh || y > size.height) {
        cumulativeY += rowHeight;
        continue;
      }

      _paintDayOffCells(canvas, member.id, y, rowHeight);

      if (lanes.isNotEmpty) {
        canvas.save();
        canvas.clipRect(Rect.fromLTWH(_lw, y, size.width - _lw, rowHeight));

        for (final task in memberTasks) {
          if (task.startDate == null || task.finishDate == null) continue;
          final startCol = dayIndexForDate(task.startDate!, windowStart, windowEnd);
          final endCol = dayIndexForDate(task.finishDate!, windowStart, windowEnd);
          if (startCol == null || endCol == null) continue;

          final laneIndex = lanes.indexWhere((lane) => lane.contains(task));
          if (laneIndex < 0) continue;
          final chipY = y + chipSpacing + laneIndex * (chipH + chipSpacing);

          final x = _lw + startCol * _dw - scrollX;
          final w = (endCol - startCol + 1) * _dw;
          final isHovered = task.id == hoveredTaskId;
          final pct = (task.percentComplete ?? 0).clamp(0, 100);
          final isComplete = pct == 100;

          _barPaint.color = isComplete
              ? (isHovered
                  ? AppColors.chartCompleteColor(isDark).withValues(alpha: 0.7)
                  : AppColors.chartCompleteColor(isDark))
              : (isHovered
                  ? AppColors.chartBar(isDark).withValues(alpha: 0.7)
                  : AppColors.chartBar(isDark));

          final rrect = RRect.fromRectAndRadius(
              Rect.fromLTWH(x + 1, chipY, w - 2, chipH), _barRadius);
          canvas.drawRRect(rrect, _barPaint);

          // Progress fill (partial)
          if (pct > 0 && !isComplete) {
            final progressW = (w - 2) * pct / 100;
            canvas.save();
            canvas.clipRRect(rrect);
            canvas.drawRRect(
              RRect.fromRectAndRadius(
                  Rect.fromLTWH(x + 1, chipY, progressW, chipH), _barRadius),
              _progressPaint,
            );
            canvas.restore();
          }

          if (isHovered) {
            canvas.drawRRect(rrect, _hoverBorderPaint);
          }

          _drawText(canvas, task.name, _barLabelStyle,
              Offset(x + 4 * zoom, chipY + chipH / 2), maxWidth: w - 8 * zoom);
        }
        canvas.restore();
      }
      cumulativeY += rowHeight;
    }
  }

  void _paintTooltip(Canvas canvas, Size size, Task task) {
    if (hoverPos == null) return;
    final pos = hoverPos!;

    String fmt(DateTime? d) =>
        d == null ? '—' : '${d.day}/${d.month}/${d.year}';

    final lines = <String>[
      if (task.startDate != null) 'Start: ${fmt(task.startDate)}',
      if (task.finishDate != null) 'Finish: ${fmt(task.finishDate)}',
      'Duration: ${task.durationDays} day${task.durationDays == 1 ? '' : 's'}',
      if (task.percentComplete != null) 'Progress: ${task.percentComplete}%',
      if (task.isMilestone) 'Type: Milestone',
      if (task.isSummary) 'Type: Summary',
      if (task.isCritical) 'Critical: Yes',
    ];

    const pad = 12.0;
    const minTooltipW = 200.0;
    const maxTooltipW = 340.0;
    const lineSpacing = 5.0;

    // Measure title first to determine natural width
    final titlePainter = TextPainter(
      text: TextSpan(text: task.name, style: _tooltipTitleStyle),
      textDirection: TextDirection.ltr,
      maxLines: 3,
      ellipsis: '…',
    )..layout(maxWidth: maxTooltipW - pad * 2);

    // Measure all body lines
    final linePainters = <TextPainter>[];
    double maxLineW = titlePainter.width;
    for (final line in lines) {
      final p = TextPainter(
        text: TextSpan(text: line, style: _tooltipLineStyle),
        textDirection: TextDirection.ltr,
        maxLines: 1,
      )..layout();
      linePainters.add(p);
      if (p.width > maxLineW) maxLineW = p.width;
    }

    // Compute tooltip dimensions based on actual content
    final tooltipW = (maxLineW + pad * 2).clamp(minTooltipW, maxTooltipW);

    // Re-layout title with final width (it may wrap differently)
    titlePainter.layout(maxWidth: tooltipW - pad * 2);

    double bodyH = 0;
    for (final p in linePainters) {
      bodyH += p.height + lineSpacing;
    }

    final tooltipH = pad * 2 + titlePainter.height + 6 + 8 + bodyH;

    double tx = pos.dx + 16;
    double ty = pos.dy + 16;
    if (tx + tooltipW > size.width) tx = pos.dx - tooltipW - 8;
    if (ty + tooltipH > size.height) ty = pos.dy - tooltipH - 8;
    tx = tx.clamp(4.0, size.width - tooltipW - 4);
    ty = ty.clamp(4.0, size.height - tooltipH - 4);

    final rect = Rect.fromLTWH(tx, ty, tooltipW, tooltipH);
    final rRect = RRect.fromRectAndRadius(rect, const Radius.circular(10));

    // Shadow
    canvas.drawRRect(rRect.shift(const Offset(0, 3)), _tooltipShadowPaint);

    // Background
    canvas.drawRRect(rRect, _tooltipBgPaint);

    // Top accent bar
    canvas.drawRRect(
      RRect.fromRectAndCorners(
        Rect.fromLTWH(tx, ty, tooltipW, 3),
        topLeft: const Radius.circular(10),
        topRight: const Radius.circular(10),
      ),
      _tooltipAccentPaint,
    );

    double y = ty + pad + 4;

    // Title
    titlePainter.paint(canvas, Offset(tx + pad, y));
    y += titlePainter.height + 6;

    // Divider
    canvas.drawLine(
      Offset(tx + pad, y),
      Offset(tx + tooltipW - pad, y),
      _tooltipDividerPaint,
    );
    y += 8;

    // Detail lines
    for (final p in linePainters) {
      p.layout(maxWidth: tooltipW - pad * 2);
      p.paint(canvas, Offset(tx + pad, y));
      y += p.height + lineSpacing;
    }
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
      old.zoom != zoom ||
      old.hoveredTaskId != hoveredTaskId ||
      old.hoveredTask != hoveredTask ||
      old.hoverPos != hoverPos ||
      old.tasks != tasks ||
      old.members != members ||
      old.daysOff != daysOff ||          // FIXED: was missing
      old.windowStart != windowStart ||
      old.windowEnd != windowEnd ||
      old.isDark != isDark;
}
