import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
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
  static const double _dayWidth = 32.0;
  static const double _rowHeight = 36.0;

  double get _maxScrollX {
    final totalW =
        (widget.windowEnd.difference(widget.windowStart).inDays + 1) * _dayWidth;
    return (totalW - 400).clamp(0.0, double.infinity);
  }

  double _maxScrollY(BoxConstraints constraints) {
    final rows = widget.mode == ChartMode.gantt
        ? widget.tasks.length
        : widget.members.length;
    final totalH = rows * _rowHeight;
    return (totalH - (constraints.maxHeight - 48.0)).clamp(0.0, double.infinity);
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, constraints) {
      return Listener(
        onPointerSignal: (event) {
          if (event is PointerScrollEvent) {
            setState(() {
              _scrollX =
                  (_scrollX + event.scrollDelta.dx).clamp(0.0, _maxScrollX);
              _scrollY = (_scrollY + event.scrollDelta.dy)
                  .clamp(0.0, _maxScrollY(constraints));
            });
          }
        },
        child: GestureDetector(
          onPanUpdate: (details) {
            setState(() {
              _scrollX =
                  (_scrollX - details.delta.dx).clamp(0.0, _maxScrollX);
              _scrollY = (_scrollY - details.delta.dy)
                  .clamp(0.0, _maxScrollY(constraints));
            });
          },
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
              today: DateTime.now(),
            ),
          ),
        ),
      );
    });
  }
}
