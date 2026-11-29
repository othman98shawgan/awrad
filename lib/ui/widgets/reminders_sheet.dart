import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../models/app_settings.dart';
import '../../models/awrad_task.dart';
import '../../services/awrad_provider.dart';
import '../../services/notification_service.dart';
import '../../services/settings_provider.dart';
import '../theme/app_theme.dart';

/// Opens a modal bottom sheet to view, add, edit, toggle, and delete
/// scheduled daily Awrad reminders.
Future<void> showRemindersSheet(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (_) => const _RemindersSheet(),
  );
}

class _RemindersSheet extends ConsumerStatefulWidget {
  const _RemindersSheet();

  @override
  ConsumerState<_RemindersSheet> createState() => _RemindersSheetState();
}

class _RemindersSheetState extends ConsumerState<_RemindersSheet>
    with WidgetsBindingObserver {
  bool _hasPermission = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _checkPermission();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _refreshPermissionStatus();
    }
  }

  Future<void> _refreshPermissionStatus() async {
    final granted = await NotificationService.instance.arePermissionsGranted();
    if (mounted) {
      setState(() => _hasPermission = granted);
    }
  }

  Future<void> _checkPermission() async {
    var granted = await NotificationService.instance.arePermissionsGranted();
    if (!granted) {
      granted = await NotificationService.instance.requestPermissions();
    }
    if (mounted) {
      setState(() => _hasPermission = granted);
    }
  }

  Future<void> _openAdd(List<AwradTask> tasks) async {
    final result = await _showReminderEditorSheet(
      context,
      tasks: tasks,
    );
    if (result == null || !mounted) return;
    await ref
        .read(settingsProvider.notifier)
        .addReminder(result.time, taskId: result.taskId);
    if (!_hasPermission) {
      final granted = await NotificationService.instance.requestPermissions();
      if (mounted) {
        setState(() => _hasPermission = granted);
      }
    }
  }

  Future<void> _openEdit(
    int index,
    ReminderTime existing,
    List<AwradTask> tasks,
  ) async {
    final validIds = tasks.map((t) => t.id).toSet();
    final result = await _showReminderEditorSheet(
      context,
      tasks: tasks,
      isEdit: true,
      initialTime: TimeOfDay(hour: existing.hour, minute: existing.minute),
      initialTaskId:
          validIds.contains(existing.taskId) ? existing.taskId : null,
    );
    if (result == null || !mounted) return;
    await ref.read(settingsProvider.notifier).updateReminder(
          index,
          time: result.time,
          taskId: result.taskId,
          clearTaskId: result.taskId == null,
        );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.awradColors;
    final theme = Theme.of(context);
    final reminders = ref.watch(settingsProvider.select((s) => s.reminders));
    final tasks = ref.watch(awradTasksProvider);
    final taskTitleById = {for (final t in tasks) t.id: t.title};

    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.68,
      minChildSize: 0.42,
      maxChildSize: 0.9,
      builder: (context, scrollController) {
        return _buildList(
          context,
          colors,
          theme,
          reminders,
          tasks,
          taskTitleById,
          scrollController,
        );
      },
    );
  }

  Widget _buildList(
    BuildContext context,
    AwradColors colors,
    ThemeData theme,
    List<ReminderTime> reminders,
    List<AwradTask> tasks,
    Map<String, String> taskTitleById,
    ScrollController scrollController,
  ) {
    final notifier = ref.read(settingsProvider.notifier);

    return Column(
      key: const ValueKey('reminders_list'),
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 16, 12),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Scheduled Reminders',
                      style: theme.textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Auto-cancels for today once completed',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: colors.mutedText,
                      ),
                    ),
                  ],
                ),
              ),
              FilledButton.icon(
                style: FilledButton.styleFrom(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                  minimumSize: const Size(0, 36),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(20),
                  ),
                ),
                onPressed: () => _openAdd(tasks),
                icon: const Icon(Icons.add_rounded, size: 18),
                label: const Text('Add'),
              ),
            ],
          ),
        ),
        if (!_hasPermission)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: colors.amberSoft,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: colors.amber.withValues(alpha: 0.4)),
              ),
              child: Row(
                children: [
                  Icon(
                    Icons.notifications_off_outlined,
                    size: 18,
                    color: colors.amberText,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Notifications are disabled in system settings.',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: colors.amberText,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  TextButton(
                    onPressed: _checkPermission,
                    child: Text(
                      'Enable',
                      style: TextStyle(
                        color: colors.amberText,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        Expanded(
          child: reminders.isEmpty
              ? LayoutBuilder(
                  builder: (context, constraints) => SingleChildScrollView(
                    controller: scrollController,
                    physics: const AlwaysScrollableScrollPhysics(),
                    child: ConstrainedBox(
                      constraints: BoxConstraints(minHeight: constraints.maxHeight),
                      child: Center(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.notifications_none_rounded,
                              size: 44,
                              color: colors.mutedText,
                            ),
                            const SizedBox(height: 10),
                            Text(
                              'No reminders scheduled yet',
                              style: theme.textTheme.titleSmall?.copyWith(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                )
              : ListView.separated(
                  controller: scrollController,
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
                  itemCount: reminders.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 8),
                  itemBuilder: (context, i) {
                    final r = reminders[i];
                    final formatted = TimeOfDay(
                      hour: r.hour,
                      minute: r.minute,
                    ).format(context);
                    final linkedTitle =
                        r.taskId != null ? taskTitleById[r.taskId!] : null;
                    final targetLabel = linkedTitle ?? 'General · All Awrad';

                    return Card(
                      child: ListTile(
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                        leading: Icon(
                          Icons.schedule_rounded,
                          color: r.enabled ? colors.emerald : colors.mutedText,
                        ),
                        title: Text(
                          formatted,
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                        subtitle: Text(
                          targetLabel,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: linkedTitle != null
                                ? colors.emerald
                                : colors.mutedText,
                            fontSize: 12,
                            fontWeight: linkedTitle != null
                                ? FontWeight.w600
                                : FontWeight.w400,
                          ),
                        ),
                        onTap: () => _openEdit(i, r, tasks),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Switch(
                              value: r.enabled,
                              activeThumbColor: colors.emerald,
                              onChanged: (val) async {
                                await notifier.toggleReminder(i, val);
                                if (val) {
                                  await NotificationService.instance
                                      .requestPermissions();
                                }
                              },
                            ),
                            IconButton(
                              tooltip: 'Delete reminder',
                              icon: Icon(
                                Icons.delete_outline_rounded,
                                size: 20,
                                color: colors.mutedText,
                              ),
                              onPressed: () => notifier.removeReminder(i),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }
}

class _ReminderEditorResult {
  final TimeOfDay time;
  final String? taskId;

  const _ReminderEditorResult({required this.time, this.taskId});
}

Future<_ReminderEditorResult?> _showReminderEditorSheet(
  BuildContext context, {
  required List<AwradTask> tasks,
  bool isEdit = false,
  TimeOfDay initialTime = const TimeOfDay(hour: 20, minute: 30),
  String? initialTaskId,
}) {
  return showModalBottomSheet<_ReminderEditorResult>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (_) => _ReminderEditorSheet(
      tasks: tasks,
      isEdit: isEdit,
      initialTime: initialTime,
      initialTaskId: initialTaskId,
    ),
  );
}

class _ReminderEditorSheet extends StatefulWidget {
  final List<AwradTask> tasks;
  final bool isEdit;
  final TimeOfDay initialTime;
  final String? initialTaskId;

  const _ReminderEditorSheet({
    required this.tasks,
    required this.isEdit,
    required this.initialTime,
    required this.initialTaskId,
  });

  @override
  State<_ReminderEditorSheet> createState() => _ReminderEditorSheetState();
}

class _ReminderEditorSheetState extends State<_ReminderEditorSheet> {
  late TimeOfDay _draftTime;
  String? _draftTaskId;

  @override
  void initState() {
    super.initState();
    _draftTime = widget.initialTime;
    _draftTaskId = widget.initialTaskId;
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.awradColors;
    final theme = Theme.of(context);

    return SafeArea(
      child: Padding(
        key: const ValueKey('reminders_editor'),
        padding: EdgeInsets.fromLTRB(
          20,
          0,
          20,
          16 + MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              widget.isEdit ? 'Edit Reminder' : 'New Reminder',
              style: theme.textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 14),
            Card(
              child: ListTile(
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
                leading: Icon(Icons.schedule_rounded, color: colors.emerald),
                title: const Text('Time'),
                trailing: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: colors.emeraldSoft,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    _draftTime.format(context),
                    style: TextStyle(
                      color: colors.emerald,
                      fontWeight: FontWeight.w700,
                      fontSize: 14,
                    ),
                  ),
                ),
                onTap: () async {
                  final picked = await showTimePicker(
                    context: context,
                    initialTime: _draftTime,
                  );
                  if (picked != null) {
                    setState(() => _draftTime = picked);
                  }
                },
              ),
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<String?>(
              initialValue: _draftTaskId,
              isExpanded: true,
              decoration: const InputDecoration(
                labelText: 'Remind for',
              ),
              items: [
                const DropdownMenuItem<String?>(
                  value: null,
                  child: Text('General · All Awrad'),
                ),
                for (final task in widget.tasks)
                  DropdownMenuItem<String?>(
                    value: task.id,
                    child: Text(
                      task.title,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
              ],
              onChanged: (val) => setState(() => _draftTaskId = val),
            ),
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: () => Navigator.of(context).pop(
                  _ReminderEditorResult(
                    time: _draftTime,
                    taskId: _draftTaskId,
                  ),
                ),
                child: Text(
                  widget.isEdit ? 'Save Reminder' : 'Add Reminder',
                ),
              ),
            ),
            const SizedBox(height: 8),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton(
                onPressed: () => Navigator.of(context).pop(),
                child: const Text('Close'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
