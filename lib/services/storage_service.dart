import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/app_models.dart';

class StorageService {
  static const _profileKey = 'profile_v1';
  static const _recordsKey = 'records_v1';
  static const _weightsKey = 'weights_v1';
  static const _readinessKey = 'readiness_v1';
  static const _settingsKey = 'settings_v1';

  Future<SharedPreferences> get _prefs => SharedPreferences.getInstance();

  Future<UserProfile> loadProfile() async {
    final raw = (await _prefs).getString(_profileKey);
    if (raw == null) return const UserProfile();
    return UserProfile.fromJson(jsonDecode(raw) as Map<String, dynamic>);
  }

  Future<void> saveProfile(UserProfile profile) async =>
      (await _prefs).setString(_profileKey, jsonEncode(profile.toJson()));

  Future<List<WorkoutRecord>> loadRecords() async {
    final raw = (await _prefs).getString(_recordsKey);
    if (raw == null) return [];
    return (jsonDecode(raw) as List<dynamic>)
        .map((e) => WorkoutRecord.fromJson(Map<String, dynamic>.from(e as Map))).toList();
  }

  Future<void> saveRecords(List<WorkoutRecord> records) async =>
      (await _prefs).setString(_recordsKey, jsonEncode(records.map((e) => e.toJson()).toList()));

  Future<List<WeightEntry>> loadWeights() async {
    final raw = (await _prefs).getString(_weightsKey);
    if (raw == null) return [];
    return (jsonDecode(raw) as List<dynamic>)
        .map((e) => WeightEntry.fromJson(Map<String, dynamic>.from(e as Map))).toList();
  }

  Future<void> saveWeights(List<WeightEntry> entries) async =>
      (await _prefs).setString(_weightsKey, jsonEncode(entries.map((e) => e.toJson()).toList()));

  Future<void> saveReadiness(Readiness value) async =>
      (await _prefs).setString(_readinessKey, jsonEncode(value.toJson()));

  Future<Readiness?> loadReadiness() async {
    final raw = (await _prefs).getString(_readinessKey);
    if (raw == null) return null;
    return Readiness.fromJson(jsonDecode(raw) as Map<String, dynamic>);
  }

  Future<Map<String, dynamic>> loadSettings() async {
    final raw = (await _prefs).getString(_settingsKey);
    return raw == null ? {'notifications': true, 'hour': 19, 'minute': 0, 'dark': false, 'vibration': true} :
      Map<String, dynamic>.from(jsonDecode(raw) as Map);
  }

  Future<void> saveSettings(Map<String, dynamic> value) async =>
      (await _prefs).setString(_settingsKey, jsonEncode(value));

  Future<String> exportAll() async {
    final p = await loadProfile();
    final r = await loadRecords();
    final w = await loadWeights();
    final s = await loadSettings();
    return const JsonEncoder.withIndent('  ').convert({
      'exportedAt': DateTime.now().toIso8601String(),
      'profile': p.toJson(),
      'records': r.map((e) => e.toJson()).toList(),
      'weights': w.map((e) => e.toJson()).toList(),
      'settings': s,
    });
  }

  Future<void> clearAll() async => (await _prefs).clear();
}
