import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/project_provider.dart';
import '../models/task.dart';
import '../models/resource.dart';
import '../widgets/chart_widget.dart';
import '../widgets/chart_painter.dart';
import '../widgets/filter_bar.dart';
import '../widgets/chat_panel.dart';
import '../services/export_service.dart';
import 'dart:io';

String _formatDate(DateTime date) =>
    '${date.day}/${date.month}/${date.year}';

String _resourceTypeToString(ResourceType type) {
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
    return Scaffold(
      appBar: AppBar(
        title: Consumer<ProjectProvider>(
          builder: (context, provider, _) =>
              Text(provider.currentProject?.name ?? 'Project'),
        ),
        backgroundColor: Theme.of(context).colorScheme.inversePrimary,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () =>
              context.read<ProjectProvider>().clearCurrentProject(),
        ),
        actions: [
          PopupMenuButton<String>(
            icon: const Icon(Icons.download),
            tooltip: 'Export',
            onSelected: (value) => _export(context, value),
            itemBuilder: (_) => const [
              PopupMenuItem(
                  value: 'gantt', child: Text('Gantt Chart (HTML)')),
              PopupMenuItem(
                  value: 'team', child: Text('Team Planner (HTML)')),
              PopupMenuItem(
                  value: 'tasks', child: Text('Task List per Member (HTML)')),
            ],
          ),
        ],
        bottom: TabBar(
          controller: _tabController,
          tabs: const [
            Tab(text: 'Gantt'),
            Tab(text: 'Team Planner'),
            Tab(text: 'Tasks'),
            Tab(text: 'Resources'),
          ],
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
                    children: const [
                      _GanttTab(),
                      _TeamPlannerTab(),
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

class _GanttTab extends StatelessWidget {
  const _GanttTab();

  @override
  Widget build(BuildContext context) {
    return Consumer<ProjectProvider>(
      builder: (context, provider, _) {
        final tasks = provider.filteredTasks;
        if (tasks.isEmpty) {
          return const Center(child: Text('No tasks in this period'));
        }
        return ChartWidget(
          mode: ChartMode.gantt,
          tasks: tasks,
          members: provider.currentResources
              .where((r) => r.isMember)
              .toList(),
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
          return const Center(child: Text('No team members in this project'));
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

class _TasksTab extends StatelessWidget {
  const _TasksTab();

  @override
  Widget build(BuildContext context) {
    return Consumer<ProjectProvider>(
      builder: (context, provider, _) {
        final tasks = provider.filteredTasks;
        if (tasks.isEmpty) {
          return const Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.task_alt, size: 64, color: Colors.grey),
                SizedBox(height: 16),
                Text('No tasks in this period'),
              ],
            ),
          );
        }
        return ListView.builder(
          itemCount: tasks.length,
          itemBuilder: (context, index) =>
              _TaskTile(task: tasks[index]),
        );
      },
    );
  }
}

class _TaskTile extends StatelessWidget {
  final Task task;
  const _TaskTile({required this.task});

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      child: ListTile(
        leading: CircleAvatar(
          backgroundColor: task.isMilestone
              ? Colors.amber.shade100
              : Colors.blue.shade100,
          child: Icon(
            task.isMilestone ? Icons.flag : Icons.task,
            color: task.isMilestone ? Colors.amber : Colors.blue,
            size: 20,
          ),
        ),
        title: Text(task.name),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (task.startDate != null)
              Text('Start: ${_formatDate(task.startDate!)}'),
            if (task.finishDate != null)
              Text('Finish: ${_formatDate(task.finishDate!)}'),
            const SizedBox(height: 4),
            LinearProgressIndicator(
              value: (task.percentComplete ?? 0) / 100,
              minHeight: 4,
            ),
          ],
        ),
        trailing: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Text(
              '${task.percentComplete ?? 0}%',
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
            Text(
              '${task.durationDays}d',
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
        ),
      ),
    );
  }
}

class _ResourcesTab extends StatelessWidget {
  const _ResourcesTab();

  @override
  Widget build(BuildContext context) {
    return Consumer<ProjectProvider>(
      builder: (context, provider, _) {
        final resources = provider.currentResources;
        if (resources.isEmpty) {
          return const Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.people, size: 64, color: Colors.grey),
                SizedBox(height: 16),
                Text('No resources yet'),
              ],
            ),
          );
        }
        return ListView.builder(
          itemCount: resources.length,
          itemBuilder: (context, index) =>
              _ResourceTile(resource: resources[index]),
        );
      },
    );
  }
}

class _ResourceTile extends StatelessWidget {
  final Resource resource;
  const _ResourceTile({required this.resource});

  @override
  Widget build(BuildContext context) {
    final isBackup = resource.isBackup;
    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      child: ListTile(
        leading: CircleAvatar(
          backgroundColor:
              isBackup ? Colors.grey.shade100 : Colors.green.shade100,
          child: Icon(
            isBackup ? Icons.person_outline : Icons.person,
            color: isBackup ? Colors.grey : Colors.green,
            size: 20,
          ),
        ),
        title: Text(
          resource.name,
          style: isBackup
              ? const TextStyle(
                  color: Colors.grey, fontStyle: FontStyle.italic)
              : null,
        ),
        subtitle: Text('Type: ${_resourceTypeToString(resource.type)}'),
        trailing: isBackup
            ? const Chip(
                label: Text('Backup',
                    style: TextStyle(fontSize: 10)),
                padding: EdgeInsets.zero,
              )
            : null,
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;

  const _InfoRow({
    required this.icon,
    required this.label,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Icon(icon, size: 18, color: Colors.grey[600]),
          const SizedBox(width: 8),
          Text('$label: ',
              style: TextStyle(color: Colors.grey[600])),
          Text(value,
              style: const TextStyle(fontWeight: FontWeight.w500)),
        ],
      ),
    );
  }
}
