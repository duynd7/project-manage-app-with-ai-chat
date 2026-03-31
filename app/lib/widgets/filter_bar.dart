import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/project_provider.dart';

class FilterBar extends StatelessWidget {
  const FilterBar({super.key});

  String _formatWindow(DateTime start, DateTime end) {
    String fmt(DateTime d) =>
        '${d.day} ${_monthAbbr(d.month)} ${d.year}';
    return '${fmt(start)} – ${fmt(end)}';
  }

  String _monthAbbr(int month) {
    const months = [
      'Jan','Feb','Mar','Apr','May','Jun',
      'Jul','Aug','Sep','Oct','Nov','Dec'
    ];
    return months[month - 1];
  }

  @override
  Widget build(BuildContext context) {
    return Consumer<ProjectProvider>(
      builder: (context, provider, _) {
        return Container(
          height: 36,
          color: Theme.of(context).colorScheme.surfaceContainerHighest,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              IconButton(
                icon: const Icon(Icons.chevron_left, size: 18),
                onPressed: () => provider.shiftFilter(-1),
                tooltip: 'Previous week',
              ),
              Text(
                _formatWindow(
                    provider.filterWindowStart, provider.filterWindowEnd),
                style: Theme.of(context).textTheme.bodySmall,
              ),
              IconButton(
                icon: const Icon(Icons.chevron_right, size: 18),
                onPressed: () => provider.shiftFilter(1),
                tooltip: 'Next week',
              ),
              const SizedBox(width: 8),
              TextButton(
                onPressed: provider.resetFilterToCurrentWeek,
                child: const Text('Today', style: TextStyle(fontSize: 12)),
              ),
            ],
          ),
        );
      },
    );
  }
}
