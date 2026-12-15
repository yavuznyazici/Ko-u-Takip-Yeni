import 'dart:convert';

enum DayKind { run, light, rest }
enum ActivityKind { run, walk, swim, mobility, rest }
enum Effort { easy, normal, hard }
enum Pain { none, mild, notable }
enum Energy { good, medium, low }
enum SleepQuality { good, medium, poor }
enum MuscleFatigue { none, mild, notable }

class UserProfile {
  const UserProfile({
    this.age = 34,
    this.gender = 'Erkek',
    this.heightCm = 181,
    this.weightKg = 85,
    this.targetWeightKg,
    this.dailySteps = 6000,
    this.level = 'Yeni başlayan',
    this.goal = '30 dakika rahat koşu',
    this.swimDays = const [6],
  });

  final int age;
  final String gender;
  final double heightCm;
  final double weightKg;
  final double? targetWeightKg;
  final int dailySteps;
  final String level;
  final String goal;
  final List<int> swimDays;

  double get bmi => heightCm <= 0 ? 0 : weightKg / ((heightCm / 100) * (heightCm / 100));

  UserProfile copyWith({
    int? age, String? gender, double? heightCm, double? weightKg,
    double? targetWeightKg, bool clearTarget = false, int? dailySteps,
    String? level, String? goal, List<int>? swimDays,
  }) => UserProfile(
    age: age ?? this.age,
    gender: gender ?? this.gender,
    heightCm: heightCm ?? this.heightCm,
    weightKg: weightKg ?? this.weightKg,
    targetWeightKg: clearTarget ? null : (targetWeightKg ?? this.targetWeightKg),
    dailySteps: dailySteps ?? this.dailySteps,
    level: level ?? this.level,
    goal: goal ?? this.goal,
    swimDays: swimDays ?? this.swimDays,
  );

  Map<String, dynamic> toJson() => {
    'age': age, 'gender': gender, 'heightCm': heightCm, 'weightKg': weightKg,
    'targetWeightKg': targetWeightKg, 'dailySteps': dailySteps, 'level': level,
    'goal': goal, 'swimDays': swimDays,
  };

  factory UserProfile.fromJson(Map<String, dynamic> j) => UserProfile(
    age: (j['age'] as num?)?.toInt() ?? 34,
    gender: j['gender'] as String? ?? 'Erkek',
    heightCm: (j['heightCm'] as num?)?.toDouble() ?? 181,
    weightKg: (j['weightKg'] as num?)?.toDouble() ?? 85,
    targetWeightKg: (j['targetWeightKg'] as num?)?.toDouble(),
    dailySteps: (j['dailySteps'] as num?)?.toInt() ?? 6000,
    level: j['level'] as String? ?? 'Yeni başlayan',
    goal: j['goal'] as String? ?? '30 dakika rahat koşu',
    swimDays: (j['swimDays'] as List<dynamic>?)?.map((e) => (e as num).toInt()).toList() ?? [6],
  );
}

class Interval {
  const Interval(this.label, this.seconds);
  final String label;
  final int seconds;
  Map<String, dynamic> toJson() => {'label': label, 'seconds': seconds};
  factory Interval.fromJson(Map<String, dynamic> j) =>
      Interval(j['label'] as String, (j['seconds'] as num).toInt());
}

class WorkoutPlan {
  const WorkoutPlan({
    required this.title, required this.description, required this.kind,
    this.intervals = const [], this.level = 1, this.reason = '',
  });
  final String title;
  final String description;
  final DayKind kind;
  final List<Interval> intervals;
  final int level;
  final String reason;
  int get totalSeconds => intervals.fold(0, (sum, i) => sum + i.seconds);
  int get runSeconds => intervals.where((i) => i.label == 'Koşu').fold(0, (s, i) => s + i.seconds);
  int get walkSeconds => intervals.where((i) => i.label == 'Yürüyüş').fold(0, (s, i) => s + i.seconds);
  Map<String, dynamic> toJson() => {
    'title': title, 'description': description, 'kind': kind.name,
    'intervals': intervals.map((e) => e.toJson()).toList(), 'level': level, 'reason': reason,
  };
  factory WorkoutPlan.fromJson(Map<String, dynamic> j) => WorkoutPlan(
    title: j['title'] as String, description: j['description'] as String,
    kind: DayKind.values.firstWhere((e) => e.name == j['kind'], orElse: () => DayKind.rest),
    intervals: (j['intervals'] as List<dynamic>? ?? []).map((e) => Interval.fromJson(Map<String, dynamic>.from(e as Map))).toList(),
    level: (j['level'] as num?)?.toInt() ?? 1, reason: j['reason'] as String? ?? '',
  );
}

class Readiness {
  const Readiness({this.sleep = SleepQuality.good, this.energy = Energy.good,
    this.fatigue = MuscleFatigue.none, this.pain = false, this.ready = 'Evet'});
  final SleepQuality sleep;
  final Energy energy;
  final MuscleFatigue fatigue;
  final bool pain;
  final String ready;
  Map<String, dynamic> toJson() => {
    'sleep': sleep.name, 'energy': energy.name, 'fatigue': fatigue.name,
    'pain': pain, 'ready': ready,
  };
  factory Readiness.fromJson(Map<String, dynamic> j) => Readiness(
    sleep: SleepQuality.values.firstWhere((e) => e.name == j['sleep'], orElse: () => SleepQuality.good),
    energy: Energy.values.firstWhere((e) => e.name == j['energy'], orElse: () => Energy.good),
    fatigue: MuscleFatigue.values.firstWhere((e) => e.name == j['fatigue'], orElse: () => MuscleFatigue.none),
    pain: j['pain'] as bool? ?? false, ready: j['ready'] as String? ?? 'Evet',
  );
}

class WorkoutRecord {
  WorkoutRecord({
    required this.date, required this.activity, required this.durationMinutes,
    this.runMinutes = 0, this.walkMinutes = 0, this.completedSets = 0,
    this.plannedSets = 0, this.effort = Effort.normal, this.pain = Pain.none,
    this.energy = Energy.good, this.note = '', this.timerBased = false,
  });
  final DateTime date;
  final ActivityKind activity;
  final int durationMinutes;
  final int runMinutes;
  final int walkMinutes;
  final int completedSets;
  final int plannedSets;
  final Effort effort;
  final Pain pain;
  final Energy energy;
  final String note;
  final bool timerBased;

  Map<String, dynamic> toJson() => {
    'date': date.toIso8601String(), 'activity': activity.name,
    'durationMinutes': durationMinutes, 'runMinutes': runMinutes, 'walkMinutes': walkMinutes,
    'completedSets': completedSets, 'plannedSets': plannedSets, 'effort': effort.name,
    'pain': pain.name, 'energy': energy.name, 'note': note, 'timerBased': timerBased,
  };
  factory WorkoutRecord.fromJson(Map<String, dynamic> j) => WorkoutRecord(
    date: DateTime.parse(j['date'] as String),
    activity: ActivityKind.values.firstWhere((e) => e.name == j['activity'], orElse: () => ActivityKind.run),
    durationMinutes: (j['durationMinutes'] as num).toInt(),
    runMinutes: (j['runMinutes'] as num?)?.toInt() ?? 0,
    walkMinutes: (j['walkMinutes'] as num?)?.toInt() ?? 0,
    completedSets: (j['completedSets'] as num?)?.toInt() ?? 0,
    plannedSets: (j['plannedSets'] as num?)?.toInt() ?? 0,
    effort: Effort.values.firstWhere((e) => e.name == j['effort'], orElse: () => Effort.normal),
    pain: Pain.values.firstWhere((e) => e.name == j['pain'], orElse: () => Pain.none),
    energy: Energy.values.firstWhere((e) => e.name == j['energy'], orElse: () => Energy.good),
    note: j['note'] as String? ?? '', timerBased: j['timerBased'] as bool? ?? false,
  );
}

class WeightEntry {
  const WeightEntry(this.date, this.kg);
  final DateTime date;
  final double kg;
  Map<String, dynamic> toJson() => {'date': date.toIso8601String(), 'kg': kg};
  factory WeightEntry.fromJson(Map<String, dynamic> j) =>
      WeightEntry(DateTime.parse(j['date'] as String), (j['kg'] as num).toDouble());
}

String encodeJson(Object value) => jsonEncode(value);
