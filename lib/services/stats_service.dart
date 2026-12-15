import '../models/app_models.dart';

class StatsSummary {
  const StatsSummary({
    required this.workouts, required this.runMinutes, required this.walkMinutes,
    required this.activeMinutes, required this.averageMinutes,
    required this.last7Days, required this.completedSets,
    required this.longestRunMinutes, required this.swimMinutes,
  });
  final int workouts, runMinutes, walkMinutes, activeMinutes, averageMinutes;
  final int last7Days, completedSets, longestRunMinutes, swimMinutes;
}

class StatsService {
  static StatsSummary summarize(List<WorkoutRecord> records) {
    final active = records.where((r) => r.activity != ActivityKind.rest).toList();
    final run = records.fold<int>(0, (s,r) => s + r.runMinutes);
    final walk = records.fold<int>(0, (s,r) => s + r.walkMinutes);
    final swim = records.where((r) => r.activity == ActivityKind.swim)
      .fold<int>(0, (s,r) => s + r.durationMinutes);
    final total = active.fold<int>(0, (s,r) => s + r.durationMinutes);
    final last7 = DateTime.now().subtract(const Duration(days: 6));
    return StatsSummary(
      workouts: records.where((r) => r.activity == ActivityKind.run).length,
      runMinutes: run, walkMinutes: walk, activeMinutes: total,
      averageMinutes: active.isEmpty ? 0 : total ~/ active.length,
      last7Days: active.where((r) => !r.date.isBefore(DateTime(last7.year,last7.month,last7.day))).length,
      completedSets: records.fold<int>(0, (s,r) => s + r.completedSets),
      longestRunMinutes: records.fold<int>(0, (m,r) => r.runMinutes > m ? r.runMinutes : m),
      swimMinutes: swim,
    );
  }
}
