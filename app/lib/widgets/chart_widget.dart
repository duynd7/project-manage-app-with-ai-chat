import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../models/days_off.dart';
import '../models/resource.dart';
import '../models/task.dart';
import 'chart_painter.dart';

class ChartWidget extends StatefulWidget {
  final ChartMode mode;
  final List<Task> tasks;
  final List<Resource> members;
  final Map<String, DaysOff> daysOff;
  final DateTime windowStart;
  final DateTime windowEnd;

  const ChartWidget({
    super.key,
    required this.mode,
    required this.tasks,
    required this.members,
    required this.daysOff,
    required this.windowStart,
    required this.windowEnd,
  });

  @override
  State<ChartWidget> createState() => _ChartWidgetState();
}

class _ChartWidgetState extends State<ChartWidget> {
  double _scrollX = 0;
  double _scrollY = 0;
  double _zoom = 1.0;

  Task? _hoveredTask;
  Offset? _hoverLocalPos;

  // Cached computed lane data for hit testing (avoids recomputing on every hover).
  Map<int, List<List<Task>>>? _lanesCache;

  static const double _baseDayWidth = 40.0;
  static const double _baseRowHeight = 52.0;
  static const double _minZoom = 0.3;
  static const double _maxZoom = 4.0;

  double get _dayWidth => _baseDayWidth * _zoom;
  double get _rowHeight => _baseRowHeight * _zoom;
  double get _headerHeight => 60.0 * _zoom;
  double get _labelWidth => 180.0 * _zoom;

  /// Normalized today (cached, recalculated only when the date changes).
  static DateTime _todayCache = DateTime.now();
  static DateTime get _today {
    final now = DateTime.now();
    if (now.year != _todayCache.year ||
        now.month != _todayCache.month ||
        now.day != _todayCache.day) {
      _todayCache = DateTime(now.year, now.month, now.day);
    }
    return _todayCache;
  }

  double get _maxScrollX {
    final totalW =
        (widget.windowEnd.difference(widget.windowStart).inDays + 1) * _dayWidth;
    return (totalW - 400).clamp(0.0, double.infinity);
  }

  /// Compute lanes once per frame and cache them for hit testing.
  Map<int, List<List<Task>>> _getLanes(List<Task> allTasks) {
    _lanesCache ??= _computeLanes(allTasks);
    return _lanesCache!;
  }

  Map<int, List<List<Task>>> _computeLanes(List<Task> allTasks) {
    final result = <int, List<List<Task>>>{};
    for (int i = 0; i < widget.members.length; i++) {
      result[i] = _taskLanes(
          allTasks.where((t) => t.resourceId == widget.members[i].id).toList());
    }
    return result;
  }

  List<List<Task>> _taskLanes(List<Task> memberTasks) {
    if (memberTasks.isEmpty) return [];
    final sorted = List<Task>.from(memberTasks)
      ..sort((a, b) =>
          (a.startDate ?? a.finishDate!).compareTo(b.startDate ?? b.finishDate!));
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
    if (laneCount == 0) return _rowHeight;
    final chipH = 22.0 * _zoom;
    final chipSpacing = 3.0 * _zoom;
    final padding = chipSpacing * 2;
    final needed = laneCount * chipH + (laneCount - 1) * chipSpacing;
    return (padding + needed).clamp(_rowHeight, double.infinity);
  }

  double get _groupHeaderHeight => _baseRowHeight * 0.6 * _zoom;

  List<GanttGroup> _buildGanttGroups() {
    final memberMap = <String, Resource>{};
    for (final m in widget.members) {
      memberMap[m.id] = m;
    }

    final grouped = <String, List<Task>>{};
    final unassigned = <Task>[];

    for (final task in widget.tasks) {
      if (task.resourceId != null && memberMap.containsKey(task.resourceId)) {
        grouped.putIfAbsent(task.resourceId!, () => []).add(task);
      } else {
        unassigned.add(task);
      }
    }

    final result = <GanttGroup>[];
    for (final m in widget.members) {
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

  double _ganttGroupedHeight() {
    double h = 0;
    for (final g in _buildGanttGroups()) {
      h += _groupHeaderHeight + g.tasks.length * _rowHeight;
    }
    return h;
  }

  double _maxScrollY(BoxConstraints constraints) {
    double totalH;
    if (widget.mode == ChartMode.teamPlanner) {
      totalH = 0;
      final lanesMap = _getLanes(widget.tasks);
      for (int i = 0; i < widget.members.length; i++) {
        final lanes = lanesMap[i] ?? [];
        totalH += _memberRowHeightFromLanes(lanes.length);
      }
    } else if (widget.mode == ChartMode.gantt && widget.members.isNotEmpty) {
      totalH = _ganttGroupedHeight();
    } else {
      totalH = widget.tasks.length * _rowHeight;
    }
    return (totalH - (constraints.maxHeight - _headerHeight))
        .clamp(0.0, double.infinity);
  }

  int get _totalDays =>
      widget.windowEnd.difference(widget.windowStart).inDays + 1;

  Task? _hitTest(Offset pos) {
    if (pos.dx < _labelWidth || pos.dy < _headerHeight) return null;
    final rowIndex = ((pos.dy + _scrollY - _headerHeight) / _rowHeight).floor();

    if (widget.mode == ChartMode.gantt) {
      if (widget.members.isNotEmpty) {
        // Grouped Gantt hit testing
        final groups = _buildGanttGroups();
        double cumulativeY = _headerHeight;
        for (final group in groups) {
          // Skip group header
          cumulativeY += _groupHeaderHeight;
          for (int i = 0; i < group.tasks.length; i++) {
            final taskY = cumulativeY + i * _rowHeight;
            if (pos.dy + _scrollY >= taskY && pos.dy + _scrollY < taskY + _rowHeight) {
              final task = group.tasks[i];
              if (task.startDate == null || task.finishDate == null) return null;
              final startCol = ChartPainter.dayIndexForDate(
                      task.startDate!, widget.windowStart, widget.windowEnd) ??
                  0;
              final endCol = ChartPainter.dayIndexForDate(
                      task.finishDate!, widget.windowStart, widget.windowEnd) ??
                  (_totalDays - 1);
              final x = _labelWidth + startCol * _dayWidth - _scrollX;
              final w = (endCol - startCol + 1) * _dayWidth;
              if (pos.dx >= x && pos.dx <= x + w) return task;
              return null;
            }
          }
          cumulativeY += group.tasks.length * _rowHeight;
        }
        return null;
      }
      // Ungrouped fallback
      if (rowIndex < 0 || rowIndex >= widget.tasks.length) return null;
      final task = widget.tasks[rowIndex];
      if (task.startDate == null || task.finishDate == null) return null;
      final startCol = ChartPainter.dayIndexForDate(
              task.startDate!, widget.windowStart, widget.windowEnd) ??
          0;
      final endCol = ChartPainter.dayIndexForDate(
              task.finishDate!, widget.windowStart, widget.windowEnd) ??
          (_totalDays - 1);
      final x = _labelWidth + startCol * _dayWidth - _scrollX;
      final w = (endCol - startCol + 1) * _dayWidth;
      if (pos.dx >= x && pos.dx <= x + w) return task;
    } else {
      double cumulativeY = _headerHeight;
      final lanesMap = _getLanes(widget.tasks);
      for (int i = 0; i < widget.members.length; i++) {
        final lanes = lanesMap[i] ?? [];
        final rowH = _memberRowHeightFromLanes(lanes.length);
        if (pos.dy + _scrollY >= cumulativeY &&
            pos.dy + _scrollY < cumulativeY + rowH) {
          final chipH = 22.0 * _zoom;
          final chipSpacing = 3.0 * _zoom;
          for (int laneIdx = 0; laneIdx < lanes.length; laneIdx++) {
            for (final task in lanes[laneIdx]) {
              if (task.startDate == null || task.finishDate == null) continue;
              final startCol = ChartPainter.dayIndexForDate(
                      task.startDate!, widget.windowStart, widget.windowEnd) ??
                  0;
              final endCol = ChartPainter.dayIndexForDate(
                      task.finishDate!, widget.windowStart, widget.windowEnd) ??
                  (_totalDays - 1);
              final x = _labelWidth + startCol * _dayWidth - _scrollX;
              final w = (endCol - startCol + 1) * _dayWidth;
              final chipY = cumulativeY + chipSpacing + laneIdx * (chipH + chipSpacing);
              if (pos.dx >= x &&
                  pos.dx <= x + w &&
                  pos.dy + _scrollY >= chipY &&
                  pos.dy + _scrollY <= chipY + chipH) {
                return task;
              }
            }
          }
          break;
        }
        cumulativeY += rowH;
      }
    }
    return null;
  }

  /// Clears cached lanes when tasks change so they are recomputed on next access.
  void _invalidateLaneCache() {
    _lanesCache = null;
  }

  @override
  void didUpdateWidget(ChartWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Invalidate lane cache when tasks or members change.
    if (oldWidget.tasks != widget.tasks ||
        oldWidget.members != widget.members) {
      _invalidateLaneCache();
    }
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, constraints) {
      final isDark = Theme.of(context).brightness == Brightness.dark;

      return MouseRegion(
        cursor:
            _hoveredTask != null ? SystemMouseCursors.click : SystemMouseCursors.basic,
        onHover: (event) {
          final hit = _hitTest(event.localPosition);
          if (hit != _hoveredTask) {
            setState(() {
              _hoveredTask = hit;
              _hoverLocalPos = hit != null ? event.localPosition : null;
            });
          }
        },
        onExit: (_) {
          if (_hoveredTask != null || _hoverLocalPos != null) {
            setState(() {
              _hoveredTask = null;
              _hoverLocalPos = null;
            });
          }
        },
        child: Listener(
          onPointerSignal: (event) {
            if (event is PointerScrollEvent) {
              final isCtrl = HardwareKeyboard.instance.isControlPressed;
              setState(() {
                if (isCtrl) {
                  final delta = -event.scrollDelta.dy / 600;
                  _zoom = (_zoom + delta).clamp(_minZoom, _maxZoom);
                  _scrollX = _scrollX.clamp(0.0, _maxScrollX);
                  _scrollY = _scrollY.clamp(0.0, _maxScrollY(constraints));
                } else {
                  final newX = (_scrollX + event.scrollDelta.dx)
                      .clamp(0.0, _maxScrollX);
                  final newY = (_scrollY + event.scrollDelta.dy)
                      .clamp(0.0, _maxScrollY(constraints));
                  if (newX != _scrollX || newY != _scrollY) {
                    _scrollX = newX;
                    _scrollY = newY;
                  }
                }
              });
            }
          },
          child: GestureDetector(
            onSecondaryTapUp: (details) {
              if (_hoveredTask != null) {
                final task = _hoveredTask!;
                final uid = task.id.startsWith('task_')
                    ? task.id.substring(5)
                    : task.id;
                Clipboard.setData(ClipboardData(text: uid));
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text('Copied UID: $uid'),
                    duration: const Duration(seconds: 1),
                  ),
                );
              }
            },
            onPanUpdate: (details) {
              setState(() {
                final newX =
                    (_scrollX - details.delta.dx).clamp(0.0, _maxScrollX);
                final newY =
                    (_scrollY - details.delta.dy).clamp(0.0, _maxScrollY(constraints));
                if (newX != _scrollX || newY != _scrollY) {
                  _scrollX = newX;
                  _scrollY = newY;
                }
              });
            },
            child: RepaintBoundary(
              child: CustomPaint(
                size: Size(constraints.maxWidth, constraints.maxHeight),
                painter: ChartPainter(
                  mode: widget.mode,
                  tasks: widget.tasks,
                  members: widget.members,
                  daysOff: widget.daysOff,
                  windowStart: widget.windowStart,
                  windowEnd: widget.windowEnd,
                  scrollX: _scrollX,
                  scrollY: _scrollY,
                  today: _today,
                  zoom: _zoom,
                  dayWidth: _baseDayWidth,
                  rowHeight: _baseRowHeight,
                  headerHeight: 60.0,
                  labelWidth: 180.0,
                  hoveredTaskId: _hoveredTask?.id,
                  hoveredTask: _hoveredTask,
                  hoverPos: _hoverLocalPos,
                  isDark: isDark,
                ),
              ),
            ),
          ),
        ),
      );
    });
  }
}
