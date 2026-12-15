
import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart' hide Interval;
import 'package:intl/intl.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:flutter/services.dart';
import 'models/app_models.dart';
import 'services/notification_service.dart';
import 'services/plan_engine.dart';
import 'services/stats_service.dart';
import 'services/storage_service.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Arayüzü önce başlat: depolama veya bildirim eklentisi hata verse bile
  // uygulama beyaz ekranda kalmasın.
  final app = AppController();
  runApp(KosuTakipApp(controller: app));

  try {
    await initializeDateFormatting('tr_TR', null);
    Intl.defaultLocale = 'tr_TR';
  } catch (error, stackTrace) {
    debugPrint('Tarih dili başlatılamadı: $error');
    debugPrintStack(stackTrace: stackTrace);
  }

  await app.initialize();
}

class AppController extends ChangeNotifier {
  final StorageService storage = StorageService();
  UserProfile profile = const UserProfile();
  List<WorkoutRecord> records = [];
  List<WeightEntry> weights = [];
  Readiness? readiness;
  Map<String, dynamic> settings = {};
  bool loading = true;

  Future<void> initialize() async {
    try {
      profile = await storage.loadProfile();
      records = await storage.loadRecords();
      weights = await storage.loadWeights();
      readiness = await storage.loadReadiness();
      settings = await storage.loadSettings();
    } catch (error, stackTrace) {
      // Bozuk/eski yerel kayıtlar uygulamanın açılmasını engellemesin.
      debugPrint('Yerel veriler yüklenemedi; varsayılanlar kullanılacak: $error');
      debugPrintStack(stackTrace: stackTrace);
      profile = const UserProfile();
      records = [];
      weights = [];
      readiness = null;
      settings = {
        'notifications': true,
        'hour': 19,
        'minute': 0,
        'dark': false,
        'vibration': true,
      };
    }

    // Bildirim eklentisi başlatılamasa bile ana uygulama kullanılabilir olmalı.
    try {
      await NotificationService.instance.initialize();
      await updateReminder();
    } catch (error, stackTrace) {
      debugPrint('Bildirimler başlatılamadı; uygulama bildirimsiz devam edecek: $error');
      debugPrintStack(stackTrace: stackTrace);
    } finally {
      loading = false;
      notifyListeners();
    }
  }

  Future<void> updateReminder() async {
    if (settings['notifications'] == false) {
      await NotificationService.instance.cancelDaily();
    } else {
      await NotificationService.instance.scheduleDaily(
        hour: (settings['hour'] as num?)?.toInt() ?? 19,
        minute: (settings['minute'] as num?)?.toInt() ?? 0,
        body: 'Bugünkü planını görmek ve kendini değerlendirmek için Koşu Takip’i aç.',
      );
    }
  }

  Future<void> saveProfile(UserProfile value) async {
    profile = value;
    await storage.saveProfile(value);
    notifyListeners();
  }

  Future<void> saveReadinessValue(Readiness value) async {
    readiness = value;
    await storage.saveReadiness(value);
    notifyListeners();
  }

  Future<void> addRecord(WorkoutRecord value) async {
    records.removeWhere((r) => _sameDay(r.date, value.date) && r.activity == value.activity);
    records.add(value);
    await storage.saveRecords(records);
    notifyListeners();
  }

  Future<void> addWeight(double kg) async {
    weights.add(WeightEntry(DateTime.now(), kg));
    await storage.saveWeights(weights);
    await saveProfile(profile.copyWith(weightKg: kg));
    notifyListeners();
  }

  Future<void> updateSettings(Map<String, dynamic> value) async {
    settings = value;
    await storage.saveSettings(value);
    await updateReminder();
    notifyListeners();
  }

  Future<void> deleteRecord(WorkoutRecord record) async {
    records.remove(record);
    await storage.saveRecords(records);
    notifyListeners();
  }

  Future<String> exportData() => storage.exportAll();

  Future<void> reset() async {
    await storage.clearAll();
    profile = const UserProfile();
    records = [];
    weights = [];
    readiness = null;
    settings = {
      'notifications': true,
      'hour': 19,
      'minute': 0,
      'dark': false,
      'vibration': true
    };
    await storage.saveProfile(profile);
    await storage.saveSettings(settings);
    await updateReminder();
    notifyListeners();
  }

  WorkoutPlan planFor(DateTime date) => PlanEngine.adapt(date, records, readiness);

  bool isCompleted(DateTime date) => records.any((r) => _sameDay(r.date, date));

  static bool _sameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;
}

class KosuTakipApp extends StatelessWidget {
  const KosuTakipApp({super.key, required this.controller});

  final AppController controller;

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: controller,
        builder: (context, _) {
          final dark = controller.settings['dark'] == true;

          return MaterialApp(
            title: 'Koşu Takip',
            debugShowCheckedModeBanner: false,
            themeMode: dark ? ThemeMode.dark : ThemeMode.light,
            theme: ThemeData(
              colorScheme: ColorScheme.fromSeed(
                seedColor: const Color(0xFF167D62),
              ),
              useMaterial3: true,
            ),
            darkTheme: ThemeData(
              colorScheme: ColorScheme.fromSeed(
                seedColor: const Color(0xFF56C6A5),
                brightness: Brightness.dark,
              ),
              useMaterial3: true,
            ),
            home: controller.loading
                ? const Scaffold(
                    body: Center(child: CircularProgressIndicator()),
                  )
                : MainShell(controller: controller),
          );
        },
      );
}

class MainShell extends StatefulWidget {
  const MainShell({super.key, required this.controller});

  final AppController controller;

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  int index = 0;

  @override
  Widget build(BuildContext context) {
    final pages = [
      HomeScreen(controller: widget.controller),
      CalendarScreen(controller: widget.controller),
      StatsScreen(controller: widget.controller),
      SettingsScreen(controller: widget.controller),
    ];

    return Scaffold(
      body: SafeArea(
        child: IndexedStack(index: index, children: pages),
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: index,
        onDestinationSelected: (v) => setState(() => index = v),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.home_outlined),
            selectedIcon: Icon(Icons.home),
            label: 'Ana Sayfa',
          ),
          NavigationDestination(
            icon: Icon(Icons.calendar_month_outlined),
            label: 'Takvim',
          ),
          NavigationDestination(
            icon: Icon(Icons.insights_outlined),
            label: 'İstatistik',
          ),
          NavigationDestination(
            icon: Icon(Icons.settings_outlined),
            label: 'Ayarlar',
          ),
        ],
      ),
    );
  }
}

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key, required this.controller});

  final AppController controller;

  @override
  Widget build(BuildContext context) {
    final today = DateTime.now();
    final plan = controller.planFor(today);
    final dayNo = today.difference(DateTime(2026, 12, 15)).inDays + 1;
    final progress = (dayNo / 90).clamp(0.0, 1.0).toDouble();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Koşu Takip'),
        actions: [
          IconButton(
            onPressed: () => _editProfile(context, controller),
            icon: const Icon(Icons.person_outline),
            tooltip: 'Profil',
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(
            DateFormat('EEEE, d MMMM y', 'tr_TR').format(today),
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 12),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Bugünün planı',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    plan.title,
                    style: Theme.of(context)
                        .textTheme
                        .headlineSmall
                        ?.copyWith(fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 6),
                  Text(plan.description),
                  const SizedBox(height: 12),
                  Text(
                    plan.reason,
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  if (plan.kind == DayKind.run && plan.intervals.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    Text(
                      '${plan.intervals.where((e) => e.label == 'Koşu').length} koşu aralığı • ${_minutes(plan.totalSeconds)} toplam süre',
                    ),
                  ],
                  const SizedBox(height: 16),
                  if (plan.kind == DayKind.run)
                    FilledButton.icon(
                      onPressed: () => Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => TimerScreen(
                            controller: controller,
                            plan: plan,
                          ),
                        ),
                      ),
                      icon: const Icon(Icons.alarm),
                      label: const Text('Alarmla başla'),
                      style: FilledButton.styleFrom(
                        minimumSize: const Size.fromHeight(54),
                      ),
                    )
                  else
                    OutlinedButton.icon(
                      onPressed: () => _recordLight(context, controller),
                      icon: const Icon(Icons.directions_walk),
                      label: const Text('Aktiviteyi kaydet'),
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size.fromHeight(52),
                      ),
                    ),
                  const SizedBox(height: 8),
                  OutlinedButton.icon(
                    onPressed: () => _readinessDialog(context, controller),
                    icon: const Icon(Icons.favorite_border),
                    label: const Text('Bugün kendimi nasıl hissediyorum?'),
                  ),
                ],
              ),
            ),
          ),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'İlk 90 günlük yolculuk',
                        style: TextStyle(fontWeight: FontWeight.bold),
                      ),
                      Text(
                        dayNo < 1
                            ? 'Başlamadı'
                            : dayNo > 90
                                ? '90 gün tamamlandı'
                                : '$dayNo / 90',
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  LinearProgressIndicator(value: progress, minHeight: 9),
                  const SizedBox(height: 8),
                  const Text(
                    '90. günden sonra da kişisel planın devam eder.',
                    style: TextStyle(fontSize: 12),
                  ),
                ],
              ),
            ),
          ),
          Card(
            child: ListTile(
              leading: const CircleAvatar(
                child: Icon(Icons.directions_run),
              ),
              title: const Text('Profil özeti'),
              subtitle: Text(
                '${controller.profile.heightCm.toStringAsFixed(0)} cm • ${controller.profile.weightKg.toStringAsFixed(1)} kg • BMI ${controller.profile.bmi.toStringAsFixed(1)}',
              ),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => _editProfile(context, controller),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Güvenlik: Şiddetli veya devam eden ağrıda egzersizi bırak ve sağlık profesyoneline danış. Göğüs ağrısı, bayılma veya ciddi nefes darlığında acil yardım al.',
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ],
      ),
    );
  }
}

String _minutes(int seconds) => '${seconds ~/ 60} dk';

Future<void> _editProfile(BuildContext context, AppController c) async {
  final age = TextEditingController(text: c.profile.age.toString());
  final height = TextEditingController(
    text: c.profile.heightCm.toStringAsFixed(0),
  );
  final weight = TextEditingController(
    text: c.profile.weightKg.toStringAsFixed(1),
  );
  final steps = TextEditingController(text: c.profile.dailySteps.toString());
  final target = TextEditingController(
    text: c.profile.targetWeightKg?.toString() ?? '',
  );

  await showDialog<void>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Text('Profil bilgileri'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _field(age, 'Yaş'),
            _field(height, 'Boy (cm)'),
            _field(weight, 'Kilo (kg)'),
            _field(steps, 'Günlük adım'),
            _field(target, 'Hedef kilo (isteğe bağlı)'),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx),
          child: const Text('Vazgeç'),
        ),
        FilledButton(
          onPressed: () async {
            final p = c.profile.copyWith(
              age: int.tryParse(age.text) ?? c.profile.age,
              heightCm: double.tryParse(
                    height.text.replaceAll(',', '.'),
                  ) ??
                  c.profile.heightCm,
              weightKg: double.tryParse(
                    weight.text.replaceAll(',', '.'),
                  ) ??
                  c.profile.weightKg,
              dailySteps: int.tryParse(steps.text) ?? c.profile.dailySteps,
              targetWeightKg: target.text.trim().isEmpty
                  ? null
                  : double.tryParse(target.text.replaceAll(',', '.')),
              clearTarget: target.text.trim().isEmpty,
            );

            await c.saveProfile(p);

            if (ctx.mounted) {
              Navigator.pop(ctx);
            }
          },
          child: const Text('Kaydet'),
        ),
      ],
    ),
  );
}

Widget _field(TextEditingController c, String label) => Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: TextField(
        controller: c,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        decoration: InputDecoration(
          labelText: label,
          border: const OutlineInputBorder(),
        ),
      ),
    );

Future<void> _readinessDialog(BuildContext context, AppController c) async {
  var sleep = SleepQuality.good;
  var energy = Energy.good;
  var fatigue = MuscleFatigue.none;
  var pain = false;
  var ready = 'Evet';

  await showDialog<void>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, set) => AlertDialog(
        title: const Text('Bugün kendimi nasıl hissediyorum?'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              DropdownButtonFormField<SleepQuality>(
                initialValue: sleep,
                decoration: const InputDecoration(labelText: 'Uyku'),
                items: const [
                  DropdownMenuItem(
                    value: SleepQuality.good,
                    child: Text('İyi'),
                  ),
                  DropdownMenuItem(
                    value: SleepQuality.medium,
                    child: Text('Orta'),
                  ),
                  DropdownMenuItem(
                    value: SleepQuality.poor,
                    child: Text('Kötü'),
                  ),
                ],
                onChanged: (v) => set(() => sleep = v ?? sleep),
              ),
              DropdownButtonFormField<Energy>(
                initialValue: energy,
                decoration: const InputDecoration(labelText: 'Enerji'),
                items: const [
                  DropdownMenuItem(
                    value: Energy.good,
                    child: Text('İyi'),
                  ),
                  DropdownMenuItem(
                    value: Energy.medium,
                    child: Text('Orta'),
                  ),
                  DropdownMenuItem(
                    value: Energy.low,
                    child: Text('Düşük'),
                  ),
                ],
                onChanged: (v) => set(() => energy = v ?? energy),
              ),
              DropdownButtonFormField<MuscleFatigue>(
                initialValue: fatigue,
                decoration: const InputDecoration(labelText: 'Kas yorgunluğu'),
                items: const [
                  DropdownMenuItem(
                    value: MuscleFatigue.none,
                    child: Text('Yok'),
                  ),
                  DropdownMenuItem(
                    value: MuscleFatigue.mild,
                    child: Text('Hafif'),
                  ),
                  DropdownMenuItem(
                    value: MuscleFatigue.notable,
                    child: Text('Belirgin'),
                  ),
                ],
                onChanged: (v) => set(() => fatigue = v ?? fatigue),
              ),
              SwitchListTile(
                title: const Text('Ağrı / rahatsızlık var'),
                value: pain,
                onChanged: (v) => set(() => pain = v),
              ),
              DropdownButtonFormField<String>(
                initialValue: ready,
                decoration: const InputDecoration(
                  labelText: 'Koşmaya hazır mıyım?',
                ),
                items: const [
                  DropdownMenuItem(
                    value: 'Evet',
                    child: Text('Evet'),
                  ),
                  DropdownMenuItem(
                    value: 'Emin değilim',
                    child: Text('Emin değilim'),
                  ),
                  DropdownMenuItem(
                    value: 'Hayır',
                    child: Text('Hayır'),
                  ),
                ],
                onChanged: (v) => set(() => ready = v ?? ready),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Atla'),
          ),
          FilledButton(
            onPressed: () async {
              await c.saveReadinessValue(
                Readiness(
                  sleep: sleep,
                  energy: energy,
                  fatigue: fatigue,
                  pain: pain,
                  ready: ready,
                ),
              );

              if (ctx.mounted) {
                Navigator.pop(ctx);
              }
            },
            child: const Text('Kaydet'),
          ),
        ],
      ),
    ),
  );
}

Future<void> _recordLight(BuildContext context, AppController c) async {
  var kind = ActivityKind.walk;
  final duration = TextEditingController(text: '25');

  await showDialog<void>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, set) => AlertDialog(
        title: const Text('Aktivite kaydı'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            DropdownButtonFormField<ActivityKind>(
              initialValue: kind,
              items: const [
                DropdownMenuItem(
                  value: ActivityKind.walk,
                  child: Text('Yürüyüş'),
                ),
                DropdownMenuItem(
                  value: ActivityKind.swim,
                  child: Text('Yüzme'),
                ),
                DropdownMenuItem(
                  value: ActivityKind.mobility,
                  child: Text('Mobilite'),
                ),
              ],
              onChanged: (v) => set(() => kind = v ?? kind),
            ),
            _field(duration, 'Süre (dakika)'),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Vazgeç'),
          ),
          FilledButton(
            onPressed: () async {
              final mins = int.tryParse(duration.text) ?? 0;

              if (mins > 0) {
                await c.addRecord(
                  WorkoutRecord(
                    date: DateTime.now(),
                    activity: kind,
                    durationMinutes: mins,
                    walkMinutes: kind == ActivityKind.walk ? mins : 0,
                  ),
                );
              }

              if (ctx.mounted) {
                Navigator.pop(ctx);
              }
            },
            child: const Text('Kaydet'),
          ),
        ],
      ),
    ),
  );
}

class TimerScreen extends StatefulWidget {
  const TimerScreen({
    super.key,
    required this.controller,
    required this.plan,
  });

  final AppController controller;
  final WorkoutPlan plan;

  @override
  State<TimerScreen> createState() => _TimerScreenState();
}

class _TimerScreenState extends State<TimerScreen>
    with WidgetsBindingObserver {
  Timer? ticker;
  late List<Interval> intervals;
  int index = 0;
  int remaining = 0;
  int elapsed = 0;
  bool running = false;
  bool waiting = false;
  bool alarmMode = true;
  DateTime? lastTick;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    intervals = widget.plan.intervals;
    remaining = intervals.isEmpty ? 0 : intervals.first.seconds;
    _startTicker();
  }

  void _startTicker() {
    ticker?.cancel();
    running = true;
    lastTick = DateTime.now();

    ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted || !running || waiting || intervals.isEmpty) return;

      setState(() {
        remaining--;
        elapsed++;

        if (remaining <= 0) {
          remaining = 0;
          running = false;
          waiting = true;
          ticker?.cancel();
          HapticFeedback.heavyImpact();
          SystemSound.play(SystemSoundType.alert);
        }
      });
    });
  }

  void _continue() {
    if (index + 1 >= intervals.length) {
      _finish();
      return;
    }

    setState(() {
      index++;
      remaining = intervals[index].seconds;
      waiting = false;
      running = true;
    });

    _startTicker();
  }

  Future<void> _finish() async {
    ticker?.cancel();

    final runSeconds = intervals
        .take(index + (waiting ? 1 : 0))
        .where((e) => e.label == 'Koşu')
        .fold<int>(0, (s, e) => s + e.seconds);

    final walkSeconds = intervals
        .take(index + (waiting ? 1 : 0))
        .where((e) => e.label == 'Yürüyüş')
        .fold<int>(0, (s, e) => s + e.seconds);

    final completed = WorkoutRecord(
      date: DateTime.now(),
      activity: ActivityKind.run,
      durationMinutes: (elapsed / 60).ceil(),
      runMinutes: runSeconds ~/ 60,
      walkMinutes: walkSeconds ~/ 60,
      completedSets: index + 1,
      plannedSets: intervals.length,
      timerBased: true,
    );

    await widget.controller.addRecord(completed);

    if (mounted) {
      await showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Antrenman tamamlandı'),
          content: Text(
            'Toplam süre: ${completed.durationMinutes} dk\n'
            'Koşu: ${completed.runMinutes} dk\n'
            'Yürüyüş: ${completed.walkMinutes} dk\n'
            'Tamamlanan aşama: ${completed.completedSets}',
          ),
          actions: [
            FilledButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Tamam'),
            ),
          ],
        ),
      );

      if (mounted) {
        Navigator.pop(context);
      }
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused && running) {
      lastTick = DateTime.now();
    }

    if (state == AppLifecycleState.resumed &&
        running &&
        lastTick != null) {
      final gap = DateTime.now().difference(lastTick!).inSeconds;

      setState(() {
        remaining =
            (remaining - gap).clamp(0, intervals[index].seconds).toInt();
        elapsed += gap;

        if (remaining == 0) {
          running = false;
          waiting = true;
          ticker?.cancel();
        }
      });

      if (running) {
        _startTicker();
      }
    }
  }

  @override
  void dispose() {
    ticker?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (intervals.isEmpty) {
      return const Scaffold(
        body: Center(
          child: Text('Bu plan için zamanlayıcı bulunmuyor.'),
        ),
      );
    }

    final current = intervals[index];
    final mins = (remaining ~/ 60).toString().padLeft(2, '0');
    final secs = (remaining % 60).toString().padLeft(2, '0');

    return Scaffold(
      appBar: AppBar(
        title: Text(alarmMode ? 'Alarmlı antrenman' : 'Antrenman'),
      ),
      body: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              'AŞAMA ${index + 1} / ${intervals.length}',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 20),
            Icon(
              current.label == 'Koşu'
                  ? Icons.directions_run
                  : Icons.directions_walk,
              size: 68,
            ),
            Text(
              waiting ? 'SÜRE DOLDU' : current.label.toUpperCase(),
              style: Theme.of(context)
                  .textTheme
                  .headlineMedium
                  ?.copyWith(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 16),
            Text(
              '$mins:$secs',
              style: const TextStyle(
                fontSize: 76,
                fontWeight: FontWeight.bold,
                fontFeatures: [],
              ),
            ),
            const SizedBox(height: 16),
            Text(
              waiting
                  ? 'Sonraki aşamaya geçmek için OK düğmesine bas.'
                  : 'Rahat tempoda ilerle. Süre dolduğunda burada bekleyeceğiz.',
            ),
            const SizedBox(height: 28),
            if (waiting)
              FilledButton.icon(
                onPressed: _continue,
                icon: const Icon(Icons.check_circle),
                label: const Text('OK / DEVAM ET'),
                style: FilledButton.styleFrom(
                  minimumSize: const Size.fromHeight(66),
                  textStyle: const TextStyle(fontSize: 20),
                ),
              )
            else
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () => setState(() {
                        running = false;
                        ticker?.cancel();
                      }),
                      icon: const Icon(Icons.pause),
                      label: const Text('Duraklat'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: () {
                        if (!running) {
                          _startTicker();
                        }
                      },
                      icon: const Icon(Icons.play_arrow),
                      label: const Text('Devam et'),
                    ),
                  ),
                ],
              ),
            const SizedBox(height: 12),
            TextButton(
              onPressed: () async {
                final ok = await showDialog<bool>(
                  context: context,
                  builder: (ctx) => AlertDialog(
                    title: const Text('Antrenmanı bitir?'),
                    content: const Text(
                      'Mevcut antrenman tamamlanmadan kapatılacak.',
                    ),
                    actions: [
                      TextButton(
                        onPressed: () => Navigator.pop(ctx, false),
                        child: const Text('Devam et'),
                      ),
                      FilledButton(
                        onPressed: () => Navigator.pop(ctx, true),
                        child: const Text('Bitir'),
                      ),
                    ],
                  ),
                );

                if (ok == true && mounted) {
                  Navigator.pop(context);
                }
              },
              child: const Text('Antrenmanı bitir'),
            ),
          ],
        ),
      ),
    );
  }
}

class CalendarScreen extends StatefulWidget {
  const CalendarScreen({super.key, required this.controller});

  final AppController controller;

  @override
  State<CalendarScreen> createState() => _CalendarScreenState();
}

class _CalendarScreenState extends State<CalendarScreen> {
  DateTime month = DateTime.now();

  @override
  Widget build(BuildContext context) {
    final first = DateTime(month.year, month.month, 1);
    final count = DateTime(month.year, month.month + 1, 0).day;
    final offset = first.weekday - 1;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Takvim'),
        actions: [
          IconButton(
            onPressed: () => setState(
              () => month = DateTime(month.year, month.month - 1),
            ),
            icon: const Icon(Icons.chevron_left),
          ),
          IconButton(
            onPressed: () => setState(
              () => month = DateTime(month.year, month.month + 1),
            ),
            icon: const Icon(Icons.chevron_right),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Center(
            child: Text(
              DateFormat('MMMM yyyy', 'tr_TR').format(month),
              style: Theme.of(context).textTheme.titleLarge,
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: ['Pzt', 'Sal', 'Çar', 'Per', 'Cum', 'Cmt', 'Paz']
                .map(
                  (e) => Expanded(
                    child: Center(
                      child: Text(
                        e,
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                    ),
                  ),
                )
                .toList(),
          ),
          const SizedBox(height: 8),
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            gridDelegate:
                const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 7,
              mainAxisSpacing: 6,
              crossAxisSpacing: 6,
            ),
            itemCount: offset + count,
            itemBuilder: (ctx, i) {
              if (i < offset) return const SizedBox();

              final day = i - offset + 1;
              final date = DateTime(month.year, month.month, day);
              final done = widget.controller.isCompleted(date);
              final plan = widget.controller.planFor(date);

              final color = done
                  ? Colors.green.withOpacity(.2)
                  : plan.kind == DayKind.rest
                      ? Theme.of(context).colorScheme.surfaceContainerHighest
                      : plan.kind == DayKind.run
                          ? Theme.of(context).colorScheme.primaryContainer
                          : Theme.of(context).colorScheme.secondaryContainer;

              return InkWell(
                onTap: () => showDialog<void>(
                  context: context,
                  builder: (d) => AlertDialog(
                    title: Text(
                      DateFormat('d MMMM yyyy', 'tr_TR').format(date),
                    ),
                    content: Text(
                      '${plan.title}\n${plan.description}'
                      '${done ? '\n\nBu gün için aktivite kaydı var.' : ''}',
                    ),
                    actions: [
                      TextButton(
                        onPressed: () => Navigator.pop(d),
                        child: const Text('Kapat'),
                      ),
                    ],
                  ),
                ),
                child: Container(
                  decoration: BoxDecoration(
                    color: color,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  alignment: Alignment.center,
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        '$day',
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                      Icon(
                        done
                            ? Icons.check_circle
                            : plan.kind == DayKind.rest
                                ? Icons.bedtime_outlined
                                : plan.kind == DayKind.run
                                    ? Icons.directions_run
                                    : Icons.directions_walk,
                        size: 14,
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
          const SizedBox(height: 16),
          const Text(
            'Yeşil: kayıt var • Koşu: koşu planı • Yürüyüş: hafif hareket • Dinlenme: planlı dinlenme',
            style: TextStyle(fontSize: 12),
          ),
        ],
      ),
    );
  }
}

class StatsScreen extends StatelessWidget {
  const StatsScreen({super.key, required this.controller});

  final AppController controller;

  @override
  Widget build(BuildContext context) {
    final s = StatsService.summarize(controller.records);
    final records = controller.records;

    final cards = <(String, String, IconData)>[
      ('Koşu antrenmanı', '${s.workouts}', Icons.directions_run),
      ('Toplam koşu', '${s.runMinutes} dk', Icons.timer),
      ('Toplam yürüyüş', '${s.walkMinutes} dk', Icons.directions_walk),
      ('Aktif süre', '${s.activeMinutes} dk', Icons.bolt),
      ('Ortalama süre', '${s.averageMinutes} dk', Icons.av_timer),
      ('Son 7 gün', '${s.last7Days} aktivite', Icons.date_range),
      ('Tamamlanan set', '${s.completedSets}', Icons.check_circle),
      ('En uzun koşu', '${s.longestRunMinutes} dk', Icons.flag),
      ('Yüzme', '${s.swimMinutes} dk', Icons.pool),
      ('Kilo kaydı', '${controller.weights.length}', Icons.monitor_weight),
    ];

    return Scaffold(
      appBar: AppBar(title: const Text('İstatistikler')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            gridDelegate:
                const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 2,
              childAspectRatio: 1.65,
              crossAxisSpacing: 10,
              mainAxisSpacing: 10,
            ),
            itemCount: cards.length,
            itemBuilder: (ctx, i) => Card(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(cards[i].$3),
                    const SizedBox(height: 6),
                    Text(
                      cards[i].$1,
                      style: const TextStyle(fontSize: 12),
                    ),
                    Text(
                      cards[i].$2,
                      style: Theme.of(context)
                          .textTheme
                          .titleLarge
                          ?.copyWith(fontWeight: FontWeight.bold),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 16),
          _StatBars(
            title: 'Son antrenman süreleri',
            values: records.reversed
                .take(7)
                .map((e) => e.durationMinutes.toDouble())
                .toList(),
          ),
          _StatBars(
            title: 'Koşu / yürüyüş dağılımı (dakika)',
            values: [s.runMinutes.toDouble(), s.walkMinutes.toDouble()],
          ),
          _StatBars(
            title: 'Aktivite türü dağılımı',
            values: [
              records
                  .where((e) => e.activity == ActivityKind.run)
                  .length
                  .toDouble(),
              records
                  .where((e) => e.activity == ActivityKind.walk)
                  .length
                  .toDouble(),
              records
                  .where((e) => e.activity == ActivityKind.swim)
                  .length
                  .toDouble(),
              records
                  .where((e) => e.activity == ActivityKind.mobility)
                  .length
                  .toDouble(),
            ],
          ),
          _StatBars(
            title: 'Zorluk algısı (kolay / normal / zor)',
            values: [
              records.where((e) => e.effort == Effort.easy).length.toDouble(),
              records.where((e) => e.effort == Effort.normal).length.toDouble(),
              records.where((e) => e.effort == Effort.hard).length.toDouble(),
            ],
          ),
          _StatBars(
            title: 'Enerji bildirimi (iyi / orta / düşük)',
            values: [
              records.where((e) => e.energy == Energy.good).length.toDouble(),
              records.where((e) => e.energy == Energy.medium).length.toDouble(),
              records.where((e) => e.energy == Energy.low).length.toDouble(),
            ],
          ),
          _StatBars(
            title: 'Ağrı bildirimi (yok / hafif / belirgin)',
            values: [
              records.where((e) => e.pain == Pain.none).length.toDouble(),
              records.where((e) => e.pain == Pain.mild).length.toDouble(),
              records.where((e) => e.pain == Pain.notable).length.toDouble(),
            ],
          ),
          _StatBars(
            title: 'Haftalık tamamlanan kayıt',
            values: _weekly(records),
          ),
          _StatBars(
            title: 'Set tamamlama',
            values: [
              records
                  .fold<int>(0, (a, b) => a + b.completedSets)
                  .toDouble(),
              records
                  .fold<int>(0, (a, b) => a + b.plannedSets)
                  .toDouble(),
            ],
          ),
          _StatBars(
            title: 'Kilo geçmişi (kg)',
            values: controller.weights.map((e) => e.kg).toList(),
          ),
          _StatBars(
            title: 'Günlük aktivite (son 7 kayıt)',
            values: records.reversed.take(7).map((e) => 1.0).toList(),
          ),
          const SizedBox(height: 12),
          const Text(
            'Grafikler yalnızca kaydedilmiş verilere dayanır. Mesafe/GPS verisi olmadığı için tempo veya mesafe tahmini yapılmaz.',
            style: TextStyle(fontSize: 12),
          ),
        ],
      ),
    );
  }

  static List<double> _weekly(List<WorkoutRecord> records) {
    final now = DateTime.now();

    return List.generate(6, (i) {
      final start = DateTime(now.year, now.month, now.day)
          .subtract(Duration(days: (5 - i) * 7 + 6));
      final end = start.add(const Duration(days: 7));

      return records
          .where((r) => !r.date.isBefore(start) && r.date.isBefore(end))
          .length
          .toDouble();
    });
  }
}

class _StatBars extends StatelessWidget {
  const _StatBars({required this.title, required this.values});

  final String title;
  final List<double> values;

  @override
  Widget build(BuildContext context) {
    final max = values.fold<double>(0, (a, b) => a > b ? a : b);

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 12),
            if (values.isEmpty || max == 0)
              const Text('Henüz yeterli kayıt yok.')
            else
              ...values.asMap().entries.map(
                    (e) => Padding(
                      padding: const EdgeInsets.only(bottom: 7),
                      child: Row(
                        children: [
                          SizedBox(
                            width: 26,
                            child: Text('${e.key + 1}'),
                          ),
                          Expanded(
                            child: LinearProgressIndicator(
                              value: e.value / max,
                              minHeight: 10,
                            ),
                          ),
                          SizedBox(
                            width: 44,
                            child: Text(
                              e.value.toStringAsFixed(0),
                              textAlign: TextAlign.end,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
          ],
        ),
      ),
    );
  }
}

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key, required this.controller});

  final AppController controller;

  @override
  Widget build(BuildContext context) {
    final settings = controller.settings;

    return Scaffold(
      appBar: AppBar(title: const Text('Ayarlar')),
      body: ListView(
        children: [
          SwitchListTile(
            title: const Text('Günlük hatırlatma'),
            subtitle: const Text('Varsayılan saat 19:00'),
            value: settings['notifications'] != false,
            onChanged: (v) => controller.updateSettings({
              ...settings,
              'notifications': v,
            }),
          ),
          ListTile(
            title: const Text('Hatırlatma saati'),
            subtitle: Text(
              '${(settings['hour'] as num?)?.toInt() ?? 19}:'
              '${((settings['minute'] as num?)?.toInt() ?? 0).toString().padLeft(2, '0')}',
            ),
            trailing: const Icon(Icons.schedule),
            onTap: () async {
              final picked = await showTimePicker(
                context: context,
                initialTime: TimeOfDay(
                  hour: (settings['hour'] as num?)?.toInt() ?? 19,
                  minute: (settings['minute'] as num?)?.toInt() ?? 0,
                ),
              );

              if (picked != null) {
                await controller.updateSettings({
                  ...settings,
                  'hour': picked.hour,
                  'minute': picked.minute,
                });
              }
            },
          ),
          SwitchListTile(
            title: const Text('Koyu tema'),
            value: settings['dark'] == true,
            onChanged: (v) => controller.updateSettings({
              ...settings,
              'dark': v,
            }),
          ),
          SwitchListTile(
            title: const Text('Titreşim tercihi'),
            value: settings['vibration'] != false,
            onChanged: (v) => controller.updateSettings({
              ...settings,
              'vibration': v,
            }),
          ),
          ListTile(
            leading: const Icon(Icons.download),
            title: const Text('Verileri dışa aktar (JSON)'),
            onTap: () async {
              final data = await controller.exportData();

              if (context.mounted) {
                await showDialog<void>(
                  context: context,
                  builder: (ctx) => AlertDialog(
                    title: const Text('JSON yedeğin hazır'),
                    content: SizedBox(
                      width: 500,
                      child: SingleChildScrollView(
                        child: SelectableText(data),
                      ),
                    ),
                    actions: [
                      TextButton(
                        onPressed: () => Navigator.pop(ctx),
                        child: const Text('Kapat'),
                      ),
                    ],
                  ),
                );
              }
            },
          ),
          ListTile(
            leading: const Icon(Icons.monitor_weight_outlined),
            title: const Text('Kilo kaydı ekle'),
            onTap: () async {
              final t = TextEditingController(
                text: controller.profile.weightKg.toString(),
              );

              await showDialog<void>(
                context: context,
                builder: (ctx) => AlertDialog(
                  title: const Text('Kilo kaydı'),
                  content: _field(t, 'Kilo (kg)'),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.pop(ctx),
                      child: const Text('Vazgeç'),
                    ),
                    FilledButton(
                      onPressed: () async {
                        final v = double.tryParse(
                          t.text.replaceAll(',', '.'),
                        );

                        if (v != null && v > 0) {
                          await controller.addWeight(v);
                        }

                        if (ctx.mounted) {
                          Navigator.pop(ctx);
                        }
                      },
                      child: const Text('Kaydet'),
                    ),
                  ],
                ),
              );
            },
          ),
          ListTile(
            leading: const Icon(Icons.delete_outline),
            title: const Text('Tüm verileri sil'),
            textColor: Theme.of(context).colorScheme.error,
            onTap: () async {
              final ok = await showDialog<bool>(
                context: context,
                builder: (ctx) => AlertDialog(
                  title: const Text('Tüm veriler silinsin mi?'),
                  content: const Text(
                    'Profil, antrenmanlar, ölçümler ve ayarlar silinecek. Bu işlem geri alınamaz.',
                  ),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.pop(ctx, false),
                      child: const Text('Vazgeç'),
                    ),
                    FilledButton(
                      onPressed: () => Navigator.pop(ctx, true),
                      child: const Text('Tümünü sil'),
                    ),
                  ],
                ),
              );

              if (ok == true) {
                await controller.reset();
              }
            },
          ),
          const Padding(
            padding: EdgeInsets.all(16),
            child: Text(
              'Bildirimlerin zamanında ulaşması Android bildirim izni, pil ayarları ve cihaz üreticisinin arka plan kısıtlarına bağlıdır.',
            ),
          ),
        ],
      ),
    );
  }
}
