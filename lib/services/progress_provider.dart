import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/awrad_status.dart';
import '../models/awrad_task.dart';
import '../models/prayer_item.dart';
import 'awrad_provider.dart';
import 'date_utils.dart';
import 'prayer_provider.dart';

/// Anchor date for the Progress tab's Weekly/Monthly view.
final progressAnchorDateProvider = StateProvider<DateTime>(
  (ref) => normalizeDate(DateTime.now()),
);

/// Whether the Progress tab is currently in Monthly (vs Weekly) mode.
final progressIsMonthlyProvider = StateProvider<bool>((ref) => true);

/// Whether the Progress tab's Monthly view uses the Hijri calendar.
final progressHijriCalendarProvider = StateProvider<bool>((ref) => false);

/// Whether the Progress tab's Weekly view shows the rolling last 7 days
/// instead of a Sunday–Saturday calendar week.
final progressRolling7DaysProvider = StateProvider<bool>((ref) => false);

/// Optional task ID filter on the Progress tab (`null` = All Awrad).
final selectedProgressWirdIdProvider = StateProvider<String?>((ref) => null);

/// Computes the current consecutive-day streak ending at [today] (or yesterday
/// if [today] has no progress yet) where `awradScore > 0`.
int computeAwradStreak(
  List<DailyProgressSummary> summaries, {
  DateTime? now,
}) {
  if (summaries.isEmpty) return 0;
  final today = normalizeDate(now ?? DateTime.now());
  final byDate = {for (final s in summaries) s.date: s};

  var cursor = today;
  if ((byDate[cursor]?.awradScore ?? 0) <= 0) {
    cursor = DateTime(today.year, today.month, today.day - 1);
  }

  var streak = 0;
  while (true) {
    final summary = byDate[cursor];
    if (summary == null || summary.awradScore <= 0) break;
    streak++;
    cursor = DateTime(cursor.year, cursor.month, cursor.day - 1);
  }
  return streak;
}

/// Computes the longest consecutive-day Awrad streak in [summaries].
int computeBestAwradStreak(List<DailyProgressSummary> summaries) {
  if (summaries.isEmpty) return 0;
  final sorted = [...summaries]..sort((a, b) => a.date.compareTo(b.date));
  var best = 0;
  var current = 0;
  DateTime? prevDate;
  for (final s in sorted) {
    if (s.awradScore <= 0) {
      current = 0;
      prevDate = s.date;
      continue;
    }
    if (prevDate != null && s.date.difference(prevDate).inDays == 1) {
      current++;
    } else {
      current = 1;
    }
    if (current > best) best = current;
    prevDate = s.date;
  }
  return best;
}

/// Computes the current consecutive-day streak ending at [today] (or yesterday
/// if [today] is not yet complete) where all 5 Fard prayers are marked done.
int computePrayerStreak(
  List<DailyProgressSummary> summaries, {
  DateTime? now,
}) {
  if (summaries.isEmpty) return 0;
  final today = normalizeDate(now ?? DateTime.now());
  final byDate = {for (final s in summaries) s.date: s};

  var cursor = today;
  if ((byDate[cursor]?.prayersDone ?? 0) < 5) {
    cursor = DateTime(today.year, today.month, today.day - 1);
  }

  var streak = 0;
  while (true) {
    final summary = byDate[cursor];
    if (summary == null || summary.prayersDone < 5) break;
    streak++;
    cursor = DateTime(cursor.year, cursor.month, cursor.day - 1);
  }
  return streak;
}

/// Aggregated Awrad + Prayer metrics for a single calendar day.
class DailyProgressSummary {
  final DateTime date;
  final int awradTotal;
  final int awradDone;
  final int awradHalfDone;
  final double awradScore;
  final int prayersDone;
  final int prayersHalfDone;
  final int prayersInMasjid;
  final int completedRakahs;
  final int totalRakahs;

  const DailyProgressSummary({
    required this.date,
    required this.awradTotal,
    required this.awradDone,
    required this.awradHalfDone,
    required this.awradScore,
    required this.prayersDone,
    required this.prayersHalfDone,
    required this.prayersInMasjid,
    required this.completedRakahs,
    required this.totalRakahs,
  });

  bool get hasPartialAwrad => awradHalfDone > 0;
}

/// Per-task completion breakdown over a selected date range.
class AwradTaskSummary {
  final String taskId;
  final String title;
  final int applicableDays;
  final int doneDays;
  final int halfDays;

  const AwradTaskSummary({
    required this.taskId,
    required this.title,
    required this.applicableDays,
    required this.doneDays,
    required this.halfDays,
  });

  double get completionRate {
    if (applicableDays == 0) return 0.0;
    return (doneDays + (halfDays * 0.5)) / applicableDays;
  }
}

/// Per-prayer completion breakdown over a selected date range.
class PrayerPeriodSummary {
  final String name;
  final int daysCount;
  final int fardDoneCount;
  final int inMasjidCount;
  final int completedRakahs;
  final int totalRakahs;

  const PrayerPeriodSummary({
    required this.name,
    required this.daysCount,
    required this.fardDoneCount,
    required this.inMasjidCount,
    required this.completedRakahs,
    required this.totalRakahs,
  });

  double get fardRate => daysCount == 0 ? 0.0 : fardDoneCount / daysCount;
}

/// Parameter object for querying progress over an inclusive date range.
class ProgressRangeQuery {
  final DateTime start;
  final DateTime end;

  ProgressRangeQuery(DateTime start, DateTime end)
      : start = normalizeDate(start),
        end = normalizeDate(end);

  @override
  bool operator ==(Object other) =>
      other is ProgressRangeQuery && other.start == start && other.end == end;

  @override
  int get hashCode => Object.hash(start, end);
}

/// Computes daily progress summaries across a date range for heatmaps & reports.
final progressRangeProvider = FutureProvider.autoDispose
    .family<List<DailyProgressSummary>, ProgressRangeQuery>((ref, query) async {
  ref.watch(awradDataVersionProvider);
  ref.watch(prayerDataVersionProvider);
  final awradRepo = ref.watch(awradRepositoryProvider);
  final prayerRepo = ref.watch(prayerRepositoryProvider);
  final tasks = ref.watch(awradTasksProvider);

  final effectiveTasks = tasks.isNotEmpty ? tasks : await awradRepo.loadTasks();
  final awradLogs = await awradRepo.loadLogsInRange(query.start, query.end);
  final prayerLogs = await prayerRepo.loadLogsInRange(query.start, query.end);

  final summaries = <DailyProgressSummary>[];
  for (final date in datesInRange(query.start, query.end)) {
    final key = formatDateKey(date);
    final applicableTasks =
        effectiveTasks.where((AwradTask t) => t.appliesTo(date)).toList();
    final awradLog = awradLogs[key];

    int done = 0;
    int half = 0;
    double scoreSum = 0.0;
    for (final task in applicableTasks) {
      final status = awradLog?.statusFor(task.id) ?? AwradStatus.notDone;
      if (status == AwradStatus.done) done++;
      if (status == AwradStatus.halfDone) half++;
      scoreSum += status.score;
    }

    final awradScore =
        applicableTasks.isEmpty ? 0.0 : scoreSum / applicableTasks.length;

    final prayerLog = prayerLogs[key] ??
        DailyPrayerLog(dateKey: key, prayers: DailyPrayerLog.defaultPrayers());

    summaries.add(
      DailyProgressSummary(
        date: date,
        awradTotal: applicableTasks.length,
        awradDone: done,
        awradHalfDone: half,
        awradScore: awradScore,
        prayersDone: prayerLog.completedPrayers,
        prayersHalfDone: prayerLog.halfDonePrayers,
        prayersInMasjid: prayerLog.inMasjidCount,
        completedRakahs: prayerLog.completedRakahs,
        totalRakahs: prayerLog.totalRakahs,
      ),
    );
  }
  return summaries;
});

/// Lightweight Awrad-only daily score lookup for the 7-day strip on HomePage.
/// Avoids loading or decoding prayer logs during horizontal date swipes.
final awradScoresRangeProvider = FutureProvider.autoDispose
    .family<Map<DateTime, double>, ProgressRangeQuery>((ref, query) async {
  ref.watch(awradDataVersionProvider);
  final awradRepo = ref.watch(awradRepositoryProvider);
  final tasks = ref.watch(awradTasksProvider);

  final effectiveTasks = tasks.isNotEmpty ? tasks : await awradRepo.loadTasks();
  final awradLogs = await awradRepo.loadLogsInRange(query.start, query.end);

  final scores = <DateTime, double>{};
  for (final date in datesInRange(query.start, query.end)) {
    final key = formatDateKey(date);
    final applicableTasks =
        effectiveTasks.where((t) => t.appliesTo(date)).toList();
    if (applicableTasks.isEmpty) {
      scores[date] = 0.0;
      continue;
    }
    final log = awradLogs[key];
    double scoreSum = 0;
    for (final task in applicableTasks) {
      final status = log?.statusFor(task.id) ?? AwradStatus.notDone;
      scoreSum += status.score;
    }
    scores[date] = scoreSum / applicableTasks.length;
  }
  return scores;
});

/// Computes per-task completion breakdown across [ProgressRangeQuery].
final awradTaskBreakdownProvider = FutureProvider.autoDispose
    .family<List<AwradTaskSummary>, ProgressRangeQuery>((ref, query) async {
  ref.watch(awradDataVersionProvider);
  final awradRepo = ref.watch(awradRepositoryProvider);
  final tasks = ref.watch(awradTasksProvider);

  final effectiveTasks = tasks.isNotEmpty ? tasks : await awradRepo.loadTasks();
  final awradLogs = await awradRepo.loadLogsInRange(query.start, query.end);
  final days = datesInRange(query.start, query.end);

  return effectiveTasks
      .where((t) => !t.isArchived)
      .map((task) {
        int applicable = 0;
        int done = 0;
        int half = 0;
        for (final date in days) {
          if (!task.appliesTo(date)) continue;
          applicable++;
          final key = formatDateKey(date);
          final status = awradLogs[key]?.statusFor(task.id) ?? AwradStatus.notDone;
          if (status == AwradStatus.done) done++;
          if (status == AwradStatus.halfDone) half++;
        }
        return AwradTaskSummary(
          taskId: task.id,
          title: task.title,
          applicableDays: applicable,
          doneDays: done,
          halfDays: half,
        );
      })
      .where((s) => s.applicableDays > 0)
      .toList();
});

/// Computes per-prayer breakdown across [ProgressRangeQuery] (elapsed days).
final prayerBreakdownProvider = FutureProvider.autoDispose
    .family<List<PrayerPeriodSummary>, ProgressRangeQuery>((ref, query) async {
  ref.watch(prayerDataVersionProvider);
  final prayerRepo = ref.watch(prayerRepositoryProvider);
  final config = ref.watch(prayerConfigProvider);
  final days = datesInRange(query.start, query.end);
  if (days.isEmpty) return const [];

  final prayerLogs = await prayerRepo.loadLogsInRange(query.start, query.end);
  final defaults = DailyPrayerLog.defaultPrayers(config);

  return List.generate(defaults.length, (i) {
    final prayerName = defaults[i].name;
    int fardDone = 0;
    int inMasjid = 0;
    int completedRakahs = 0;
    int totalRakahs = 0;

    for (final date in days) {
      final key = formatDateKey(date);
      final log = prayerLogs[key];
      final item = (log != null && i < log.prayers.length)
          ? log.prayers[i]
          : defaults[i];
      if (item.fardDone) fardDone++;
      if (item.inMasjid) inMasjid++;
      completedRakahs += item.completedRakahs;
      totalRakahs += item.totalRakahs;
    }

    return PrayerPeriodSummary(
      name: prayerName,
      daysCount: days.length,
      fardDoneCount: fardDone,
      inMasjidCount: inMasjid,
      completedRakahs: completedRakahs,
      totalRakahs: totalRakahs,
    );
  });
});

/// Daily progress record for a single Awrad task.
class WirdDayProgress {
  final DateTime date;
  final bool isApplicable;
  final AwradStatus status;
  final String? note;

  const WirdDayProgress({
    required this.date,
    required this.isApplicable,
    required this.status,
    this.note,
  });

  double get score => isApplicable ? status.score : 0.0;
}

/// Parameter object for querying a single Wird's progress over an inclusive range.
class WirdRangeQuery {
  final String taskId;
  final DateTime start;
  final DateTime end;

  WirdRangeQuery(this.taskId, DateTime start, DateTime end)
      : start = normalizeDate(start),
        end = normalizeDate(end);

  @override
  bool operator ==(Object other) =>
      other is WirdRangeQuery &&
      other.taskId == taskId &&
      other.start == start &&
      other.end == end;

  @override
  int get hashCode => Object.hash(taskId, start, end);
}

/// Computes the current streak of consecutive *applicable* days for a single
/// Wird where `status != AwradStatus.notDone`. Non-scheduled days are skipped,
/// and if [today] is applicable but not yet done, the streak checks the
/// previous scheduled day.
int computeWirdStreak(
  List<WirdDayProgress> days, {
  DateTime? now,
}) {
  if (days.isEmpty) return 0;
  final today = normalizeDate(now ?? DateTime.now());
  final applicable = days
      .where((d) => d.isApplicable && !d.date.isAfter(today))
      .toList()
    ..sort((a, b) => a.date.compareTo(b.date));
  if (applicable.isEmpty) return 0;

  var i = applicable.length - 1;
  if (applicable[i].date == today &&
      applicable[i].status == AwradStatus.notDone) {
    i--;
  }

  var streak = 0;
  while (i >= 0 && applicable[i].status != AwradStatus.notDone) {
    streak++;
    i--;
  }
  return streak;
}

/// Computes the longest streak of consecutive *applicable* days for a single
/// Wird where `status != AwradStatus.notDone`.
int computeBestWirdStreak(List<WirdDayProgress> days) {
  if (days.isEmpty) return 0;
  final applicable = days.where((d) => d.isApplicable).toList()
    ..sort((a, b) => a.date.compareTo(b.date));

  var best = 0;
  var current = 0;
  for (final day in applicable) {
    if (day.status != AwradStatus.notDone) {
      current++;
      if (current > best) best = current;
    } else {
      current = 0;
    }
  }
  return best;
}

/// Loads daily progress for a single Awrad task across [WirdRangeQuery].
final wirdProgressRangeProvider = FutureProvider.autoDispose
    .family<List<WirdDayProgress>, WirdRangeQuery>((ref, query) async {
  ref.watch(awradDataVersionProvider);
  final awradRepo = ref.watch(awradRepositoryProvider);
  final tasks = ref.watch(awradTasksProvider);

  final effectiveTasks = tasks.isNotEmpty ? tasks : await awradRepo.loadTasks();
  AwradTask? task;
  for (final t in effectiveTasks) {
    if (t.id == query.taskId) {
      task = t;
      break;
    }
  }
  if (task == null) return const [];

  final awradLogs = await awradRepo.loadLogsInRange(query.start, query.end);
  return datesInRange(query.start, query.end).map((date) {
    final key = formatDateKey(date);
    final log = awradLogs[key];
    return WirdDayProgress(
      date: date,
      isApplicable: task!.appliesTo(date),
      status: log?.statusFor(task.id) ?? AwradStatus.notDone,
      note: log?.noteFor(task.id),
    );
  }).toList();
});
