import 'package:awrad/main.dart';
import 'package:awrad/models/app_settings.dart';
import 'package:awrad/services/settings_provider.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets(
      'Settings opens Scheduled Reminders modal (General or specific Wird) and unlocks Developer Mode',
      (tester) async {
    await tester.pumpWidget(const ProviderScope(child: OradApp()));
    await tester.pumpAndSettle();

    // Import Daily Essentials so a Wird exists to link in the reminder dropdown
    await tester.tap(find.text('Tap here to choose from templates'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Daily Essentials'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Add'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Add'));
    await tester.pumpAndSettle();

    await tester.tap(
      find.descendant(
        of: find.byType(NavigationBar),
        matching: find.text('Settings'),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Guest Mode'), findsOneWidget);
    expect(find.text('Manage Awrad Tasks'), findsOneWidget);

    // Open Scheduled Reminders modal and add a reminder linked to a specific Wird
    await tester.scrollUntilVisible(
      find.text('Scheduled Reminders'),
      200,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.tap(find.text('Scheduled Reminders'));
    await tester.pumpAndSettle();

    expect(find.text('No reminders scheduled yet'), findsOneWidget);
    await tester.tap(find.text('Add'));
    await tester.pumpAndSettle();

    expect(find.text('New Reminder'), findsOneWidget);
    expect(find.text('General · All Awrad'), findsOneWidget);

    // Pick "Quran" from the dropdown
    await tester.tap(find.text('General · All Awrad'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Quran').last);
    await tester.pumpAndSettle();

    await tester.tap(find.text('Add Reminder'));
    await tester.pumpAndSettle();

    expect(find.text('Quran'), findsOneWidget);
    expect(find.byTooltip('Delete reminder'), findsOneWidget);

    // Dismiss modal
    Navigator.of(tester.element(find.text('Scheduled Reminders').last)).pop();
    await tester.pumpAndSettle();

    expect(find.text('1 active · 1 total'), findsOneWidget);

    // Keep Screen Awake is hidden until Developer Mode is unlocked (7 taps on version)
    expect(find.text('Keep Screen Awake'), findsNothing);

    final versionFinder = find.textContaining('Awrad v');
    await tester.scrollUntilVisible(
      versionFinder,
      200,
      scrollable: find.byType(Scrollable).last,
    );
    for (int i = 0; i < 7; i++) {
      await tester.tap(versionFinder);
      await tester.pump();
    }
    await tester.pumpAndSettle();

    expect(find.text('DEVELOPER'), findsOneWidget);
    expect(find.text('Keep Screen Awake'), findsOneWidget);
  });

  test('AppSettings.fromMap and SettingsNotifier keep reminders sorted by time',
      () async {
    final decoded = AppSettings.fromMap({
      'reminders': [
        {'hour': 21, 'minute': 15, 'enabled': true},
        {'hour': 5, 'minute': 30, 'enabled': true, 'taskId': 't1'},
        {'hour': 5, 'minute': 30, 'enabled': true},
        {'hour': 14, 'minute': 0, 'enabled': false},
      ],
    });
    expect(
      decoded.reminders.map((r) => (r.hour, r.minute, r.taskId)).toList(),
      [
        (5, 30, null),
        (5, 30, 't1'),
        (14, 0, null),
        (21, 15, null),
      ],
    );

    final container = ProviderContainer();
    addTearDown(container.dispose);

    final notifier = container.read(settingsProvider.notifier);
    await notifier.addReminder(const TimeOfDay(hour: 22, minute: 0));
    await notifier.addReminder(const TimeOfDay(hour: 6, minute: 15));
    await notifier.addReminder(const TimeOfDay(hour: 13, minute: 45));

    expect(
      container
          .read(settingsProvider)
          .reminders
          .map((r) => (r.hour, r.minute))
          .toList(),
      [(6, 15), (13, 45), (22, 0)],
    );

    // Editing the 06:15 reminder (index 0) to 18:00 re-sorts it after 13:45
    await notifier.updateReminder(0, time: const TimeOfDay(hour: 18, minute: 0));
    expect(
      container
          .read(settingsProvider)
          .reminders
          .map((r) => (r.hour, r.minute))
          .toList(),
      [(13, 45), (18, 0), (22, 0)],
    );
  });

  testWidgets('Reminder editor Close button returns to list without saving',
      (tester) async {
    await tester.pumpWidget(const ProviderScope(child: OradApp()));
    await tester.pumpAndSettle();

    await tester.tap(
      find.descendant(
        of: find.byType(NavigationBar),
        matching: find.text('Settings'),
      ),
    );
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(
      find.text('Scheduled Reminders'),
      200,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.tap(find.text('Scheduled Reminders'));
    await tester.pumpAndSettle();

    final listHeight =
        tester.getSize(find.byKey(const ValueKey('reminders_list'))).height;

    await tester.tap(find.text('Add'));
    await tester.pumpAndSettle();
    expect(find.text('New Reminder'), findsOneWidget);
    expect(find.text('Add Reminder'), findsOneWidget);
    expect(find.text('Close'), findsOneWidget);

    final editorHeight =
        tester.getSize(find.byKey(const ValueKey('reminders_editor'))).height;
    expect(editorHeight, lessThan(listHeight));

    await tester.tap(find.text('Close'));
    await tester.pumpAndSettle();

    expect(find.text('Scheduled Reminders'), findsWidgets);
    expect(find.text('No reminders scheduled yet'), findsOneWidget);
    final restoredListHeight =
        tester.getSize(find.byKey(const ValueKey('reminders_list'))).height;
    expect(restoredListHeight, closeTo(listHeight, 1.0));

    // Add a reminder so the ListView is mounted, then open Add & Close again
    // to verify DraggableScrollableSheet animates without ScrollController conflicts.
    await tester.tap(find.text('Add'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Add Reminder'));
    await tester.pumpAndSettle();
    expect(find.byTooltip('Delete reminder'), findsOneWidget);

    await tester.tap(find.text('Add'));
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Close'));
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pumpAndSettle();
    expect(find.byTooltip('Delete reminder'), findsOneWidget);
  });
}
