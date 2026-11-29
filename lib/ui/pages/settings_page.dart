import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../models/awrad_status.dart';
import '../../services/awrad_provider.dart';
import '../../services/backup_provider.dart';
import '../../services/date_utils.dart';
import '../../services/notification_service.dart';
import '../../services/settings_provider.dart';
import '../theme/app_theme.dart';
import '../widgets/awrad_logo.dart';
import '../widgets/backup_restore_sheet.dart';
import '../widgets/manage_awrad_sheet.dart';
import '../widgets/prayer_sunnah_sheet.dart';
import '../widgets/reminders_sheet.dart';
import '../widgets/template_import_sheet.dart';

class SettingsPage extends ConsumerStatefulWidget {
  const SettingsPage({super.key});

  @override
  ConsumerState<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends ConsumerState<SettingsPage> {
  int _versionTapCount = 0;

  void _handleVersionTap(bool currentlyEnabled) {
    if (currentlyEnabled) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(content: Text('Developer mode is already enabled.')),
        );
      return;
    }

    _versionTapCount++;
    final remaining = 7 - _versionTapCount;
    if (remaining <= 0) {
      _versionTapCount = 0;
      ref.read(settingsProvider.notifier).setDeveloperMode(true);
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(content: Text('Developer mode enabled!')),
        );
    } else if (_versionTapCount >= 3) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            duration: const Duration(seconds: 1),
            content: Text(
              'Tap $remaining more ${remaining == 1 ? 'time' : 'times'} for Developer Mode',
            ),
          ),
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(settingsProvider);
    final notifier = ref.read(settingsProvider.notifier);
    final taskCount = ref.watch(awradTasksProvider).length;
    final colors = context.awradColors;
    final theme = Theme.of(context);

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: colors.emeraldSoft,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(
                    Icons.person_outline_rounded,
                    color: colors.emerald,
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Text(
                            'Guest Mode',
                            style: theme.textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: colors.emeraldSoft,
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Text(
                              'Local',
                              style: TextStyle(
                                color: colors.emerald,
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Stored locally on this device',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: colors.mutedText,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 18),
        const _SectionHeader(title: 'AWRAD & PRAYERS'),
        const SizedBox(height: 8),
        Card(
          child: Column(
            children: [
              ListTile(
                leading: Icon(Icons.playlist_add, color: colors.emerald),
                title: const Text('Import Awrad Templates'),
                subtitle: const Text('Browse curated daily & Ramadan lists'),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: () => showTemplateImportSheet(context),
              ),
              const Divider(),
              ListTile(
                leading: Icon(Icons.checklist_rounded, color: colors.emerald),
                title: const Text('Manage Awrad Tasks'),
                subtitle: Text('$taskCount active · Edit, delete, or reorder'),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: () => showManageAwradSheet(context),
              ),
              const Divider(),
              ListTile(
                leading: Icon(Icons.tune_rounded, color: colors.emerald),
                title: const Text('Customize Sunnah Prayers'),
                subtitle: const Text('Mu’akkadah & Mustahabbah rak‘ahs'),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: () => showPrayerSunnahSheet(context),
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        const _SectionHeader(title: 'PREFERENCES'),
        const SizedBox(height: 8),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(Icons.palette_outlined, color: colors.emerald),
                    const SizedBox(width: 12),
                    Text(
                      'Theme Appearance',
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  child: SegmentedButton<ThemeMode>(
                    segments: const [
                      ButtonSegment(
                        value: ThemeMode.light,
                        icon: Icon(Icons.light_mode_outlined, size: 18),
                        label: Text('Light'),
                      ),
                      ButtonSegment(
                        value: ThemeMode.dark,
                        icon: Icon(Icons.dark_mode_outlined, size: 18),
                        label: Text('Dark'),
                      ),
                      ButtonSegment(
                        value: ThemeMode.system,
                        icon: Icon(Icons.brightness_auto_outlined, size: 18),
                        label: Text('System'),
                      ),
                    ],
                    selected: {settings.themeMode},
                    onSelectionChanged: (selection) {
                      notifier.setThemeMode(selection.first);
                    },
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        Card(
          child: ListTile(
            leading: Icon(Icons.notifications_outlined, color: colors.emerald),
            title: const Text('Scheduled Reminders'),
            subtitle: Text(
              settings.reminders.isEmpty
                  ? 'None scheduled · Tap to add'
                  : '${settings.reminders.where((r) => r.enabled).length} active · ${settings.reminders.length} total',
            ),
            trailing: const Icon(Icons.chevron_right_rounded),
            onTap: () => showRemindersSheet(context),
          ),
        ),
        const SizedBox(height: 18),
        const _SectionHeader(title: 'BACKUP & RESTORE'),
        const SizedBox(height: 8),
        Card(
          child: Column(
            children: [
              ListTile(
                leading: Icon(Icons.ios_share_rounded, color: colors.emerald),
                title: const Text('Save / Export Backup'),
                subtitle: const Text('Save Awrad only or full progress'),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: () => showExportBackupSheet(context),
              ),
              const Divider(),
              ListTile(
                leading: Icon(Icons.file_open_outlined, color: colors.emerald),
                title: const Text('Import from File'),
                subtitle: const Text('Restore a backup or friend’s template'),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: () => pickAndImportBackup(context, ref),
              ),
              const Divider(),
              Consumer(
                builder: (context, ref, _) {
                  final autoBackupAsync = ref.watch(autoBackupInfoProvider);
                  final info = autoBackupAsync.valueOrNull;
                  final subtitle = info == null
                      ? 'Saves automatically as you track'
                      : 'Last saved: ${formatBackupTimestamp(info.createdAt)}';
                  return ListTile(
                    leading: Icon(Icons.history_rounded, color: colors.emerald),
                    title: const Text('Local Auto-Backup'),
                    subtitle: Text(subtitle),
                    trailing: const Icon(Icons.chevron_right_rounded),
                    onTap: () => showAutoBackupDialog(context, ref, info),
                  );
                },
              ),
            ],
          ),
        ),
        if (settings.developerModeEnabled) ...[
          const SizedBox(height: 18),
          const _SectionHeader(title: 'DEVELOPER'),
          const SizedBox(height: 8),
          Card(
            child: Column(
              children: [
                SwitchListTile(
                  secondary: Icon(
                    Icons.screen_lock_portrait_outlined,
                    color: colors.emerald,
                  ),
                  title: const Text('Keep Screen Awake'),
                  subtitle: const Text('Prevent dimming during recitation'),
                  value: settings.keepScreenAwake,
                  activeThumbColor: colors.emerald,
                  onChanged: notifier.setKeepScreenAwake,
                ),
                const Divider(),
                ListTile(
                  leading: Icon(
                    Icons.notifications_active_outlined,
                    color: colors.emerald,
                  ),
                  title: const Text('Send Test Notification'),
                  subtitle: const Text('Verify daily reminder notification'),
                  onTap: () async {
                    final today = normalizeDate(DateTime.now());
                    final tasks = ref
                        .read(awradTasksProvider)
                        .where((t) => t.appliesTo(today));
                    final log = ref.read(dailyAwradLogProvider(today));
                    final remaining = tasks
                        .where((t) => log.statusFor(t.id) != AwradStatus.done)
                        .length;
                    final sent = await NotificationService.instance
                        .sendTestNotification(
                      remainingAwradCount: remaining,
                    );
                    if (!sent && context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text(
                            'Notifications are disabled. Enable them in system settings.',
                          ),
                        ),
                      );
                    }
                  },
                ),
                const Divider(),
                ListTile(
                  leading: Icon(
                    Icons.event_note_outlined,
                    color: colors.emerald,
                  ),
                  title: const Text('Scheduled Notifications'),
                  subtitle:
                      const Text('Inspect OS pending queue & exact alarm status'),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => showModalBottomSheet<void>(
                    context: context,
                    isScrollControlled: true,
                    useSafeArea: true,
                    showDragHandle: true,
                    builder: (_) => const _ScheduledNotificationsSheet(),
                  ),
                ),
                const Divider(),
                ListTile(
                  leading: Icon(Icons.code_off_rounded, color: colors.mutedText),
                  title: const Text('Hide Developer Mode'),
                  onTap: () {
                    setState(() => _versionTapCount = 0);
                    notifier.setDeveloperMode(false);
                  },
                ),
              ],
            ),
          ),
        ],
        const SizedBox(height: 20),
        Center(
          child: InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: () => _handleVersionTap(settings.developerModeEnabled),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const AwradLogo(size: 48),
                  const SizedBox(height: 8),
                  Text(
                    'Awrad v1.0.3',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: colors.mutedText,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _SectionHeader extends StatelessWidget {
  final String title;

  const _SectionHeader({required this.title});

  @override
  Widget build(BuildContext context) {
    final colors = context.awradColors;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: Text(
        title,
        style: Theme.of(context).textTheme.labelSmall?.copyWith(
              color: colors.emerald,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.8,
            ),
      ),
    );
  }
}

class _ScheduledNotificationsSheet extends StatefulWidget {
  const _ScheduledNotificationsSheet();

  @override
  State<_ScheduledNotificationsSheet> createState() =>
      _ScheduledNotificationsSheetState();
}

class _ScheduledNotificationsSheetState
    extends State<_ScheduledNotificationsSheet> {
  late Future<NotificationDiagnostics> _future;

  @override
  void initState() {
    super.initState();
    _future = NotificationService.instance.getDiagnostics();
  }

  void _refresh() {
    setState(() {
      _future = NotificationService.instance.getDiagnostics();
    });
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.awradColors;
    final theme = Theme.of(context);

    return SafeArea(
      child: SizedBox(
        height: MediaQuery.sizeOf(context).height * 0.65,
        child: FutureBuilder<NotificationDiagnostics>(
          future: _future,
          builder: (context, snapshot) {
            final data = snapshot.data;
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 4, 12, 12),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Scheduled Notifications',
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      IconButton(
                        tooltip: 'Refresh',
                        onPressed: _refresh,
                        icon: const Icon(Icons.refresh_rounded),
                      ),
                    ],
                  ),
                ),
                if (snapshot.connectionState == ConnectionState.waiting &&
                    data == null)
                  const Expanded(
                    child: Center(child: CircularProgressIndicator()),
                  )
                else if (data != null) ...[
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                    child: Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: theme.colorScheme.surfaceContainerHighest
                            .withValues(alpha: 0.45),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _DiagRow(label: 'Timezone', value: data.timezone),
                          const SizedBox(height: 4),
                          _DiagRow(
                            label: 'Notifications',
                            value: data.notificationsEnabled
                                ? 'Granted'
                                : 'Denied',
                            valueColor: data.notificationsEnabled
                                ? colors.emerald
                                : colors.amberText,
                          ),
                          const SizedBox(height: 4),
                          _DiagRow(
                            label: 'Exact Alarms',
                            value: data.exactAlarmsAllowed
                                ? 'Allowed'
                                : 'Denied (inexact fallback)',
                            valueColor: data.exactAlarmsAllowed
                                ? colors.emerald
                                : colors.amberText,
                          ),
                          const SizedBox(height: 4),
                          _DiagRow(
                            label: 'OS Pending Count',
                            value: '${data.pendingRequests.length}',
                          ),
                        ],
                      ),
                    ),
                  ),
                  Expanded(
                    child: data.pendingRequests.isEmpty
                        ? Center(
                            child: Text(
                              'No pending notifications in OS queue.',
                              style: theme.textTheme.bodyMedium?.copyWith(
                                color: colors.mutedText,
                              ),
                            ),
                          )
                        : ListView.separated(
                            padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
                            itemCount: data.pendingRequests.length,
                            separatorBuilder: (_, __) =>
                                const SizedBox(height: 8),
                            itemBuilder: (_, index) {
                              final req = data.pendingRequests[index];
                              return Container(
                                padding: const EdgeInsets.all(12),
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(
                                    color: theme.colorScheme.outlineVariant,
                                  ),
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        Text(
                                          '#${req.id}',
                                          style: theme.textTheme.labelSmall
                                              ?.copyWith(
                                            color: colors.emerald,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                        Expanded(
                                          child: Text(
                                            req.title ?? '(no title)',
                                            style: theme.textTheme.bodyMedium
                                                ?.copyWith(
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                    if (req.body != null) ...[
                                      const SizedBox(height: 4),
                                      Text(
                                        req.body!,
                                        style: theme.textTheme.bodySmall,
                                      ),
                                    ],
                                    if (req.payload != null &&
                                        req.payload!.isNotEmpty) ...[
                                      const SizedBox(height: 6),
                                      Text(
                                        'Trigger: ${req.payload}',
                                        style: theme.textTheme.labelSmall
                                            ?.copyWith(
                                          color: colors.mutedText,
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                              );
                            },
                          ),
                  ),
                ],
              ],
            );
          },
        ),
      ),
    );
  }
}

class _DiagRow extends StatelessWidget {
  final String label;
  final String value;
  final Color? valueColor;

  const _DiagRow({
    required this.label,
    required this.value,
    this.valueColor,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(label, style: theme.textTheme.bodySmall),
        Text(
          value,
          style: theme.textTheme.bodySmall?.copyWith(
            fontWeight: FontWeight.w700,
            color: valueColor,
          ),
        ),
      ],
    );
  }
}
