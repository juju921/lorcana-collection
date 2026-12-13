import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/coach.dart';
import '../models/deck.dart';
import '../models/lorcana_card.dart';
import 'coach_progress.dart';
import 'price_service.dart';

/// Coach IA : lit le méta du jour (public) et pose les questions à la
/// fonction Supabase « coach », qui seule détient la clé API Claude.
class CoachService extends ChangeNotifier {
  CoachService({http.Client? client}) : _http = client ?? http.Client();

  final http.Client _http;
  final progress = CoachProgress();

  /// Questions restantes aujourd'hui (connu après le premier appel).
  int? remaining;

  /// La dernière réponse a été donnée en mode invité (sans compte).
  bool guest = false;
  CoachMeta? meta;
  String? metaError;
  bool loading = false;

  /// Le méta affiché est la dernière copie gardée sur l'appareil.
  bool metaOffline = false;
  static const _offlineMetaKey = 'offline_meta_v1';

  Future<CoachMeta?> _offlineMeta() async {
    try {
      final raw = (await SharedPreferences.getInstance()).getString(_offlineMetaKey);
      return raw == null ? null : CoachMeta.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    } catch (_) {
      return null;
    }
  }

  static String get metaUrl => '${PriceService.baseUrl}/coach/meta.json';

  Future<void> loadMeta({bool force = false}) async {
    if (loading || (meta != null && !force)) return;
    loading = true;
    notifyListeners();
    try {
      final res = await _http.get(Uri.parse(metaUrl));
      if (res.statusCode != 200) {
        throw CoachException(res.statusCode == 400 || res.statusCode == 404
            ? "le méta n'a pas encore été calculé."
            : 'erreur HTTP ${res.statusCode}.');
      }
      final body = utf8.decode(res.bodyBytes);
      meta = CoachMeta.fromJson(jsonDecode(body) as Map<String, dynamic>);
      metaError = null;
      metaOffline = false;
      try {
        await (await SharedPreferences.getInstance()).setString(_offlineMetaKey, body);
      } catch (_) {}
    } catch (e) {
      // Hors ligne : on reprend le dernier méta téléchargé.
      final cached = await _offlineMeta();
      if (cached != null) {
        meta = cached;
        metaOffline = true;
        metaError = null;
      } else {
        metaError = 'Méta indisponible : $e';
      }
    }
    loading = false;
    notifyListeners();
  }

  /// Cartes du deck telles qu'envoyées au coach.
  static List<Map<String, Object?>> deckPayload(Deck deck, Map<String, LorcanaCard> byId) => [
        for (final e in deck.cards.entries)
          if (byId[e.key] case final c?)
            {
              'qty': e.value,
              'name': c.fullName,
              'ink': c.allInks.join('/'),
              'cost': c.cost,
              'type': c.types.join('/'),
              'inkable': c.inkwell,
              'strength': c.strength,
              'willpower': c.willpower,
              'lore': c.lore,
              'text': c.text,
            },
      ];

  /// Appel brut à la fonction « coach ». Renvoie la réponse JSON du coach.
  /// Lève une [CoachException] avec un message lisible.
  Future<Map<String, dynamic>> call({
    required SupabaseClient client,
    required String mode,
    Deck? deck,
    Map<String, LorcanaCard> byId = const {},
    String? opponent,
    Map<String, Object?> extra = const {},
    List<({bool fromUser, String text})> history = const [],
  }) async {
    try {
      final res = await client.functions.invoke('coach', body: {
        'mode': mode,
        'format': deck?.format.name ?? 'core',
        if (deck != null) 'deck': {'name': deck.name, 'cards': deckPayload(deck, byId)},
        if (opponent != null && opponent.isNotEmpty) 'opponent': opponent,
        ...extra,
        if (client.auth.currentSession == null) 'guestId': await progress.guestId(),
        'history': [
          for (final m in history) {'role': m.fromUser ? 'user' : 'assistant', 'content': m.text},
        ],
      });
      final data = res.data as Map<String, dynamic>;
      remaining = (data['remaining'] as num?)?.toInt() ?? remaining;
      guest = data['guest'] == true;
      notifyListeners();
      return (data['answer'] as Map).cast<String, dynamic>();
    } on FunctionException catch (e) {
      final details = e.details;
      final msg = details is Map ? details['error'] : null;
      throw CoachException(msg is String
          ? msg
          : e.status == 404
              ? "Le coach n'est pas encore installé sur le serveur."
              : 'Le coach ne répond pas (erreur ${e.status}).');
    } catch (e) {
      if (e is CoachException) rethrow;
      throw CoachException('Le coach ne répond pas : $e');
    }
  }

  /// Pose une question (matchup, quoi jouer, question libre).
  Future<({CoachAnswer answer, int? remaining})> ask({
    required SupabaseClient client,
    required CoachMode mode,
    Deck? deck,
    Map<String, LorcanaCard> byId = const {},
    String? opponent,
    String? question,
    String? pasted,
    List<({bool fromUser, String text})> history = const [],
  }) async {
    final answer = await call(
      client: client,
      mode: mode.name,
      deck: deck,
      byId: byId,
      opponent: opponent,
      extra: {
        if (question != null && question.trim().isNotEmpty) 'question': question.trim(),
        if (pasted != null && pasted.trim().isNotEmpty) 'pasted': pasted.trim(),
      },
      history: history,
    );
    return (answer: CoachAnswer.fromJson(answer), remaining: remaining);
  }
}

class CoachException implements Exception {
  CoachException(this.message);
  final String message;
  @override
  String toString() => message;
}
