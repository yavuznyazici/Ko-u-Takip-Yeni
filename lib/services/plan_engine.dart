import '../models/app_models.dart';

class PlanEngine {
  static final DateTime startDate = DateTime(2026, 12, 15);

  static const List<List<List<int>>> _weeks = [
    [[60,120,8]], [[90,120,8]], [[120,120,7]], [[180,120,6]],
    [[240,120,5]], [[300,120,4]], [[480,120,3]], [[600,120,3]],
    [[720,120,2],[360,0,1]], [[900,120,2]], [[1200,180,1],[600,0,1]],
    [[1500,0,1]], [[1800,0,1]],
  ];

  static int levelFor(DateTime date) {
    final day = DateTime(date.year, date.month, date.day)
        .difference(DateTime(startDate.year, startDate.month, startDate.day)).inDays;
    if (day < 0) return 1;
    return (day ~/ 7 + 1).clamp(1, 13).toInt();
  }

  static WorkoutPlan basePlan(DateTime date, {int? forcedLevel}) {
    final weekday = date.weekday; // Mon=1..Sun=7
    final level = (forcedLevel ?? levelFor(date)).clamp(1, 13).toInt();
    if (weekday == DateTime.tuesday || weekday == DateTime.thursday || weekday == DateTime.saturday) {
      final spec = _weeks[level - 1];
      final intervals = <Interval>[];
      for (final block in spec) {
        final run = block[0], walk = block[1], reps = block[2];
        for (var i = 0; i < reps; i++) {
          intervals.add(Interval('Koşu', run));
          if (walk > 0) intervals.add(Interval('Yürüyüş', walk));
        }
      }
      return WorkoutPlan(
        title: 'Koşu-yürüyüş antrenmanı',
        description: 'Seviye $level • Kontrollü tempo. Konuşabilecek kadar rahat kal.',
        kind: DayKind.run, intervals: intervals, level: level,
        reason: 'Başlangıç planındaki haftalık koşu-yürüyüş şablonu.',
      );
    }
    if (weekday == DateTime.monday || weekday == DateTime.friday) {
      return const WorkoutPlan(
        title: 'Hafif hareket',
        description: '20–30 dakika rahat yürüyüş veya uygunsa yüzme. İstersen mobilite yap.',
        kind: DayKind.light, reason: 'Hafif hareket ve toparlanma günü.',
      );
    }
    return const WorkoutPlan(
      title: 'Dinlenme günü',
      description: 'Bugün dinlen. Toparlanmak da programın bir parçası.',
      kind: DayKind.rest, reason: 'Planlı dinlenme günü.',
    );
  }

  static WorkoutPlan adapt(DateTime date, List<WorkoutRecord> records, Readiness? readiness) {
    final base = basePlan(date);
    if (base.kind == DayKind.rest) return base;
    final now = DateTime(date.year, date.month, date.day);
    final sorted = [...records]..sort((a,b) => b.date.compareTo(a.date));
    final latest = sorted.isEmpty ? null : sorted.first;
    final daysSince = latest == null ? 99 : now.difference(DateTime(latest.date.year, latest.date.month, latest.date.day)).inDays;
    final recent = sorted.take(3).toList();
    final hardTwice = recent.length >= 2 && recent[0].effort == Effort.hard && recent[1].effort == Effort.hard;
    final recentPain = recent.any((r) => r.pain == Pain.notable);
    final mildPain = recent.any((r) => r.pain == Pain.mild);
    if ((readiness?.pain ?? false) || recentPain) {
      return WorkoutPlan(title: 'Dinlenme önerisi',
        description: 'Ağrı bildirimi nedeniyle koşu yoğunluğu artırılmadı. Gerekirse sağlık profesyoneline danış.',
        kind: DayKind.rest, level: base.level, reason: 'Ağrı bildirimi güvenlik önceliğiyle değerlendirildi.');
    }
    if (hardTwice || readiness?.energy == Energy.low ||
        readiness?.fatigue == MuscleFatigue.notable || readiness?.sleep == SleepQuality.poor) {
      return WorkoutPlan(title: 'Hafif toparlanma',
        description: 'Bugün rahat yürüyüş veya hafif mobilite seç; kendini zorlamak zorunda değilsin.',
        kind: DayKind.light, level: base.level,
        reason: hardTwice ? 'Son iki antrenman zor geçti.' : 'Hazırlık kontrolünde düşük enerji, kötü uyku veya belirgin yorgunluk bildirildi.');
    }
    if (daysSince >= 7) {
      return WorkoutPlan(title: 'Güvenli dönüş',
        description: '20 dakika rahat yürüyüş veya kısa ve kolay koş-yürü. Eksik günleri telafi etme.',
        kind: DayKind.light, level: base.level,
        reason: '7 gün veya daha uzun ara verildi; seviye artırılmadı.');
    }
    if (daysSince >= 4) {
      return WorkoutPlan(title: 'Kolay dönüş antrenmanı',
        description: 'Mevcut seviyenin yaklaşık yarısı kadar kolay koş-yürü veya rahat yürüyüş.',
        kind: DayKind.light, level: base.level,
        reason: 'Son antrenmandan sonra 4–6 gün geçti; yoğunluk artırılmadı.');
    }
    if (mildPain || readiness?.energy == Energy.medium ||
        readiness?.ready == 'Emin değilim') {
      return WorkoutPlan(title: 'Kontrollü hafif gün',
        description: 'Planı hafiflet: rahat yürüyüş veya koşu sürelerini azaltılmış koş-yürü.',
        kind: DayKind.light, level: base.level,
        reason: 'Toparlanma yanıtlarında temkinli yaklaşım gerektiği görüldü.');
    }
    return WorkoutPlan(
      title: base.title, description: base.description, kind: base.kind,
      intervals: base.intervals, level: base.level,
      reason: 'Son kayıtlar yoğunluk artışını gerektirmiyor; plan kontrollü sürdürülüyor.');
  }

  static bool canAdvance(List<WorkoutRecord> records) {
    final runs = records.where((r) => r.activity == ActivityKind.run).toList()
      ..sort((a,b) => b.date.compareTo(a.date));
    if (runs.length < 3) return false;
    final last = runs.take(3).toList();
    return last.every((r) => r.effort != Effort.hard && r.pain == Pain.none && r.energy != Energy.low);
  }
}
