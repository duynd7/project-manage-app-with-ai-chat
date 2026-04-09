import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/project_provider.dart';
import '../providers/theme_controller.dart';
import '../models/task.dart';
import '../models/resource.dart';
import '../widgets/chart_widget.dart';
import '../widgets/chart_painter.dart';
import '../widgets/filter_bar.dart';
import '../widgets/chat_panel.dart';
import '../widgets/chat_controller.dart';
import '../services/export_service.dart';
import 'dart:io';

String _fmtDate(DateTime date) => '${date.day}/${date.month}/${date.year}';

String _resourceTypeLabel(ResourceType type) {
  switch (type) {
    case ResourceType.member:
      return 'Member';
    case ResourceType.backup:
      return 'Backup';
  }
}

class ProjectViewerScreen extends StatefulWidget {
  const ProjectViewerScreen({super.key});

  @override
  State<ProjectViewerScreen> createState() => _ProjectViewerScreenState();
}

class _ProjectViewerScreenState extends State<ProjectViewerScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 4, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          tooltip: 'Back to projects',
          onPressed: () =>
              context.read<ProjectProvider>().clearCurrentProject(),
        ),
        title: Consumer<ProjectProvider>(
          builder: (context, provider, _) => Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                provider.currentProject?.name ?? 'Project',
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              Text(
                '${provider.currentResources.length} resources',
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
        titleSpacing: 0,
        actions: [
          Consumer<ThemeController>(
            builder: (context, themeCtrl, _) => IconButton(
              icon: Icon(themeCtrl.icon),
              tooltip: themeCtrl.tooltip,
              onPressed: themeCtrl.cycle,
            ),
          ),
          PopupMenuButton<String>(
            icon: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: colorScheme.primary.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.download, size: 16, color: colorScheme.primary),
                  const SizedBox(width: 6),
                  Text(
                    'Export',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: colorScheme.primary,
                    ),
                  ),
                ],
              ),
            ),
            tooltip: 'Export',
            onSelected: (value) => _export(context, value),
            itemBuilder: (_) => [
              const PopupMenuItem(
                value: 'gantt',
                child: _ExportItem(
                  icon: Icons.view_timeline_outlined,
                  label: 'Gantt Chart',
                  desc: 'HTML',
                ),
              ),
              const PopupMenuItem(
                value: 'team',
                child: _ExportItem(
                  icon: Icons.people_outline,
                  label: 'Team Planner',
                  desc: 'HTML',
                ),
              ),
              const PopupMenuItem(
                value: 'tasks',
                child: _ExportItem(
                  icon: Icons.task_alt_outlined,
                  label: 'Task List per Member',
                  desc: 'HTML',
                ),
              ),
            ],
          ),
          const SizedBox(width: 8),
        ],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(44),
          child: Container(
            decoration: BoxDecoration(
              border: Border(
                bottom: BorderSide(
                  color: colorScheme.outlineVariant.withValues(alpha: 0.5),
                ),
              ),
            ),
            child: TabBar(
              controller: _tabController,
              isScrollable: true,
              tabAlignment: TabAlignment.start,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              tabs: [
                _TabChip(
                  icon: Icons.view_timeline_outlined,
                  label: 'Gantt',
                  isSelected: true,
                ),
                _TabChip(
                  icon: Icons.people_outline,
                  label: 'Team Planner',
                ),
                _TabChip(
                  icon: Icons.task_alt_outlined,
                  label: 'Tasks',
                ),
                _TabChip(
                  icon: Icons.badge_outlined,
                  label: 'Resources',
                ),
              ],
            ),
          ),
        ),
      ),
      body: Row(
        children: [
          Expanded(
            child: Column(
              children: [
                const FilterBar(),
                Expanded(
                  child: TabBarView(
                    controller: _tabController,
                    children: [
                      const _GanttTab(),
                      const _TeamPlannerTab(),
                      _TasksTab(),
                      _ResourcesTab(),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const ChatPanel(),
        ],
      ),
    );
  }

  Future<void> _export(BuildContext context, String type) async {
    final provider = context.read<ProjectProvider>();
    final projectName = provider.currentProject?.name ?? 'Project';
    final tasks = provider.filteredTasks;
    final members = provider.currentResources;
    final windowStart = provider.filterWindowStart;
    final windowEnd = provider.filterWindowEnd;

    String html;
    String defaultName;
    switch (type) {
      case 'gantt':
        html = ExportService.buildGanttHtml(
            projectName: projectName,
            windowStart: windowStart,
            windowEnd: windowEnd,
            tasks: tasks,
            members: members);
        defaultName = 'gantt.html';
      case 'team':
        html = ExportService.buildTeamPlannerHtml(
            projectName: projectName,
            windowStart: windowStart,
            windowEnd: windowEnd,
            tasks: tasks,
            members: members);
        defaultName = 'team-planner.html';
      default:
        html = ExportService.buildTaskListHtml(
            projectName: projectName,
            windowStart: windowStart,
            windowEnd: windowEnd,
            tasks: tasks,
            members: members);
        defaultName = 'task-list.html';
    }

    final path = await FilePicker.platform.saveFile(
      dialogTitle: 'Save Export',
      fileName: defaultName,
      type: FileType.custom,
      allowedExtensions: ['html'],
    );

    if (path != null) {
      await File(path).writeAsString(html);
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Exported to $path')),
        );
      }
    }
  }
}

class _TabChip extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool isSelected;

  const _TabChip({
    required this.icon,
    required this.label,
    this.isSelected = false,
  });

  @override
  Widget build(BuildContext context) {
    return Tab(
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 16),
          const SizedBox(width: 6),
          Text(label),
        ],
      ),
    );
  }
}

class _ExportItem extends StatelessWidget {
  final IconData icon;
  final String label;
  final String desc;

  const _ExportItem({
    required this.icon,
    required this.label,
    required this.desc,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, size: 18),
        const SizedBox(width: 12),
        Expanded(child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: const TextStyle(fontSize: 14)),
            Text(desc, style: Theme.of(context).textTheme.bodySmall),
          ],
        )),
      ],
    );
  }
}

class _GanttTab extends StatelessWidget {
  const _GanttTab();

  @override
  Widget build(BuildContext context) {
    return Consumer<ProjectProvider>(
      builder: (context, provider, _) {
        final tasks = provider.filteredTasks;
        if (tasks.isEmpty) {
          return const _EmptyState(
            icon: Icons.view_timeline_outlined,
            title: 'No tasks in this period',
            subtitle: 'Adjust the date range using the filter bar above',
          );
        }
        return ChartWidget(
          mode: ChartMode.gantt,
          tasks: tasks,
          members: provider.currentResources.where((r) => r.isMember).toList(),
          daysOff: provider.currentDaysOff,
          windowStart: provider.filterWindowStart,
          windowEnd: provider.filterWindowEnd,
        );
      },
    );
  }
}

class _TeamPlannerTab extends StatelessWidget {
  const _TeamPlannerTab();

  @override
  Widget build(BuildContext context) {
    return Consumer<ProjectProvider>(
      builder: (context, provider, _) {
        final members =
            provider.currentResources.where((r) => r.isMember).toList();
        if (members.isEmpty) {
          return const _EmptyState(
            icon: Icons.people_outline,
            title: 'No team members',
            subtitle: 'Add resources to see the team planner',
          );
        }
        return ChartWidget(
          mode: ChartMode.teamPlanner,
          tasks: provider.filteredTasks,
          members: members,
          daysOff: provider.currentDaysOff,
          windowStart: provider.filterWindowStart,
          windowEnd: provider.filterWindowEnd,
        );
      },
    );
  }
}

class _TasksTab extends StatefulWidget {
  const _TasksTab();

  @override
  State<_TasksTab> createState() => _TasksTabState();
}

class _TasksTabState extends State<_TasksTab> with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return Consumer<ProjectProvider>(
      builder: (context, provider, _) {
        final tasks = provider.filteredTasks;
        if (tasks.isEmpty) {
          return const _EmptyState(
            icon: Icons.task_alt_outlined,
            title: 'No tasks in this period',
            subtitle: 'Adjust the date range using the filter bar above',
          );
        }
        return ListView.builder(
          padding: const EdgeInsets.fromLTRB(24, 16, 24, 24),
          itemCount: tasks.length,
          itemBuilder: (context, index) => _TaskCard(task: tasks[index]),
        );
      },
    );
  }
}

class _TaskCard extends StatelessWidget {
  final Task task;

  const _TaskCard({required this.task});

  String _extractUid(String taskId) {
    // Task IDs are formatted as 'task_$uid'
    if (taskId.startsWith('task_')) return taskId.substring(5);
    return taskId;
  }

  void _tagTask(BuildContext context) {
    final controller = context.read<ChatController>();
    controller.addTag(TaskTag(
      taskId: task.id,
      uid: _extractUid(task.id),
      name: task.name,
    ));
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final isMilestone = task.isMilestone;
    final isSummary = task.isSummary;
    final progress = task.percentComplete ?? 0;

    final accentColor = isMilestone
        ? const Color(0xFFF59E0B)
        : isSummary
            ? const Color(0xFF6366F1)
            : const Color(0xFF10B981);

    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: InkWell(
        onTap: () => _tagTask(context),
        borderRadius: BorderRadius.circular(12),
        child: Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  // Status indicator dot
                  Container(
                    width: 10,
                    height: 10,
                    decoration: BoxDecoration(
                      color: accentColor,
                      shape: BoxShape.circle,
                      boxShadow: [
                        BoxShadow(
                          color: accentColor.withValues(alpha: 0.3),
                          blurRadius: 4,
                          spreadRadius: 1,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 10),
                  // Task type badge
                  if (isMilestone)
                    _TypeBadge(label: 'Milestone', color: const Color(0xFFF59E0B))
                  else if (isSummary)
                    _TypeBadge(label: 'Summary', color: const Color(0xFF6366F1)),
                  if (isMilestone || isSummary) const SizedBox(width: 6),
                  // Task name
                  Expanded(
                    child: Text(
                      task.name,
                      style: textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  // Progress percentage
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: accentColor.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      '$progress%',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: accentColor,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              // Progress bar
              ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: LinearProgressIndicator(
                  value: progress / 100,
                  minHeight: 5,
                  backgroundColor: colorScheme.surfaceContainerHighest,
                  valueColor: AlwaysStoppedAnimation(accentColor),
                ),
              ),
              const SizedBox(height: 12),
              // Date info row
              Row(
                children: [
                  if (task.startDate != null) ...[
                    Icon(Icons.play_arrow_outlined, size: 14, color: colorScheme.onSurfaceVariant),
                    const SizedBox(width: 4),
                    Text(
                      _fmtDate(task.startDate!),
                      style: textTheme.bodySmall?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                  const SizedBox(width: 12),
                  Icon(Icons.arrow_right_alt, size: 14, color: colorScheme.onSurfaceVariant),
                  const SizedBox(width: 12),
                  if (task.finishDate != null) ...[
                    Icon(Icons.stop_outlined, size: 14, color: colorScheme.onSurfaceVariant),
                    const SizedBox(width: 4),
                    Text(
                      _fmtDate(task.finishDate!),
                      style: textTheme.bodySmall?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                  const Spacer(),
                  Icon(Icons.schedule, size: 14, color: colorScheme.onSurfaceVariant),
                  const SizedBox(width: 4),
                  Text(
                    '${task.durationDays}d',
                    style: textTheme.bodySmall?.copyWith(
                      fontWeight: FontWeight.w600,
                      color: colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
      ),
    );
  }
}

class _TypeBadge extends StatelessWidget {
  final String label;
  final Color color;

  const _TypeBadge({required this.label, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(4),
        border: Border.all(color: color.withValues(alpha: 0.2)),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 10,
          fontWeight: FontWeight.w700,
          color: color,
        ),
      ),
    );
  }
}

class _ResourcesTab extends StatefulWidget {
  const _ResourcesTab();

  @override
  State<_ResourcesTab> createState() => _ResourcesTabState();
}

class _ResourcesTabState extends State<_ResourcesTab> with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return Consumer<ProjectProvider>(
      builder: (context, provider, _) {
        final resources = provider.currentResources;
        if (resources.isEmpty) {
          return const _EmptyState(
            icon: Icons.badge_outlined,
            title: 'No resources yet',
            subtitle: 'Resources will appear here when added to the project',
          );
        }
        return ListView.builder(
          padding: const EdgeInsets.fromLTRB(24, 16, 24, 24),
          itemCount: resources.length,
          itemBuilder: (context, index) => _ResourceCard(resource: resources[index]),
        );
      },
    );
  }
}

class _ResourceCard extends StatelessWidget {
  final Resource resource;

  const _ResourceCard({required this.resource});

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final isBackup = resource.isBackup;
    final accentColor = isBackup ? colorScheme.outline : const Color(0xFF10B981);

    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              // Avatar
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: accentColor.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Center(
                  child: Text(
                    resource.name.isNotEmpty
                        ? resource.name[0].toUpperCase()
                        : '?',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                      color: accentColor,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 14),
              // Info
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      resource.name,
                      style: textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w600,
                        fontStyle: isBackup ? FontStyle.italic : null,
                        color: isBackup ? colorScheme.outline : null,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      _resourceTypeLabel(resource.type),
                      style: textTheme.bodySmall?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              // Badge
              if (isBackup)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: colorScheme.outlineVariant.withValues(alpha: 0.3),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    'Backup',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: colorScheme.outline,
                    ),
                  ),
                )
              else
                Container(
                  width: 8,
                  height: 8,
                  decoration: BoxDecoration(
                    color: const Color(0xFF10B981),
                    shape: BoxShape.circle,
                    boxShadow: [
                      BoxShadow(
                        color: const Color(0xFF10B981).withValues(alpha: 0.4),
                        blurRadius: 4,
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;

  const _EmptyState({
    required this.icon,
    required this.title,
    required this.subtitle,
  });

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 64,
              height: 64,
              decoration: BoxDecoration(
                color: colorScheme.primary.withValues(alpha: 0.06),
                borderRadius: BorderRadius.circular(18),
              ),
              child: Icon(
                icon,
                size: 32,
                color: colorScheme.primary.withValues(alpha: 0.5),
              ),
            ),
            const SizedBox(height: 16),
            Text(
              title,
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w600,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 6),
            Text(
              subtitle,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: colorScheme.onSurfaceVariant,
              ),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}
