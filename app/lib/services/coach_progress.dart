import 'dart:convert';
import 'dart:math';

import 'package:shared_preferences/shared_preferences.dart';

/// Progression du joueur avec le coach, par deck, gardée sur l'appareil :
/// notes de mulligan, situations réussies, leçons terminées (et leur texte,
/// pour ne pas repayer une leçon déjà générée).
class CoachProgress {
  SharedPreferences? _prefs;

  Future<SharedPreferences> get _p async => _prefs ??= await SharedPreferences.getInstance();

  String _k(String deckId, String what) => 'coach_${what}_$deckId';

  /// Identifiant aléatoire de l'appareil, pour le quota du mode invité.
  Future<String> guestId() async {
    final prefs = await _p;
    final existing = prefs.getString('coach_guest_id');
    if (existing != null) return existing;
    final random = Random.secure();
    final id = List.generate(32, (_) => random.nextInt(16).toRadixString(16)).join();
    await prefs.setString('coach_guest_id', id);
    return id;
  }

  Future<List<int>> drillScores(String deckId) async =>
      (await _p).getStringList(_k(deckId, 'drills'))?.map(int.parse).toList() ?? [];

  Future<void> addDrillScore(String deckId, int score) async {
    final scores = [...await drillScores(deckId), score];
    await (await _p).setStringList(
        _k(deckId, 'drills'), scores.skip(scores.length > 50 ? scores.length - 50 : 0).map((s) => '$s').toList());
  }

  Future<(int, int)> scenarioRecord(String deckId) async {
    final l = (await _p).getStringList(_k(deckId, 'scenarios')) ?? const ['0', '0'];
    return (int.parse(l[0]), int.parse(l[1]));
  }

  Future<void> addScenario(String deckId, bool correct) async {
    final (ok, total) = await scenarioRecord(deckId);
    await (await _p).setStringList(_k(deckId, 'scenarios'), ['${ok + (correct ? 1 : 0)}', '${total + 1}']);
  }

  Future<List<String>> seenScenarios(String deckId) async =>
      (await _p).getStringList(_k(deckId, 'seen')) ?? [];

  Future<void> addSeenScenario(String deckId, String title) async {
    final seen = [...await seenScenarios(deckId), title];
    await (await _p).setStringList(_k(deckId, 'seen'), seen.skip(seen.length > 20 ? seen.length - 20 : 0).toList());
  }

  Future<Set<int>> lessonsDone(String deckId) async =>
      ((await _p).getStringList(_k(deckId, 'lessons')) ?? const []).map(int.parse).toSet();

  Future<void> markLessonDone(String deckId, int index) async {
    final done = {...await lessonsDone(deckId), index};
    await (await _p).setStringList(_k(deckId, 'lessons'), done.map((i) => '$i').toList());
  }

  Future<Map<String, dynamic>?> cachedLesson(String deckId, int index) async {
    final raw = (await _p).getString(_k(deckId, 'lesson$index'));
    return raw == null ? null : jsonDecode(raw) as Map<String, dynamic>;
  }

  Future<void> cacheLesson(String deckId, int index, Map<String, dynamic> lesson) async =>
      (await _p).setString(_k(deckId, 'lesson$index'), jsonEncode(lesson));
}
