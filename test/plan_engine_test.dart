import 'package:flutter_test/flutter_test.dart';
import 'package:kosu_takip/models/app_models.dart';
import 'package:kosu_takip/services/plan_engine.dart';
import 'package:kosu_takip/services/stats_service.dart';

void main() {
  group('PlanEngine', () {
    test('90 günlük başlangıç tarihleri doğru seviyeyi üretir', () {
      expect(PlanEngine.levelFor(DateTime(2026, 12, 15)), 1);
      expect(PlanEngine.levelFor(DateTime(2026, 12, 21)), 1);
      expect(PlanEngine.levelFor(DateTime(2026, 12, 22)), 2);
      expect(PlanEngine.levelFor(DateTime(2027, 3, 14)), 13);
    });

    test('haftalık koşu günleri ve dinlenme günleri tanımlı', () {
      expect(PlanEngine.basePlan(DateTime(2026, 12, 15)).kind, DayKind.run);
      expect(PlanEngine.basePlan(DateTime(2026, 12, 16)).kind, DayKind.rest);
      expect(PlanEngine.basePlan(DateTime(2026, 12, 17)).kind, DayKind.run);
      expect(PlanEngine.basePlan(DateTime(2026, 12, 18)).kind, DayKind.light);
    });

    test('ağrı bildirimi yoğunluk artışını durdurur', () {
      final result = PlanEngine.adapt(DateTime(2026, 12, 15), [], const Readiness(pain: true));
      expect(result.kind, DayKind.rest);
    });

    test('uzun aradan sonra güvenli dönüş önerir', () {
      final old = WorkoutRecord(date: DateTime(2026, 12, 1), activity: ActivityKind.run,
        durationMinutes: 20, runMinutes: 10, effort: Effort.easy);
      final result = PlanEngine.adapt(DateTime(2026, 12, 15), [old], null);
      expect(result.title, 'Güvenli dönüş');
    });
  });

  test('istatistikler kayıtları doğru toplar', () {
    final records = [
      WorkoutRecord(date: DateTime(2026,12,15), activity: ActivityKind.run, durationMinutes: 30, runMinutes: 15, walkMinutes: 15, completedSets: 8),
      WorkoutRecord(date: DateTime(2026,12,17), activity: ActivityKind.swim, durationMinutes: 25),
    ];
    final s = StatsService.summarize(records);
    expect(s.workouts, 1);
    expect(s.runMinutes, 15);
    expect(s.walkMinutes, 15);
    expect(s.activeMinutes, 55);
    expect(s.completedSets, 8);
    expect(s.swimMinutes, 25);
  });
}
