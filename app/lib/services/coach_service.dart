import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/coach.dart';
import '../models/deck.dart';
import '../models/lorcana_card.dart';
import 'price_service.dart';

/// Coach IA : lit le méta du jour (public) et pose les questions à la
/// fonction Supabase « coach », qui seule détient la clé API Claude.
class CoachService extends ChangeNotifier {
  CoachService({http.Client? client}) : _http = client ?? http.Client();

  final http.Client _http;
  CoachMeta? meta;
  String? metaError;
  bool loading = false;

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
      meta = CoachMeta.fromJson(jsonDecode(utf8.decode(res.bodyBytes)) as Map<String, dynamic>);
      metaError = null;
    } catch (e) {
      metaError = 'Méta indisponible : $e';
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
            },
      ];

  /// Pose une question. Lève une [CoachException] avec un message lisible.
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
    try {
      final res = await client.functions.invoke('coach', body: {
        'mode': mode.name,
        'format': deck?.format.name ?? 'core',
        if (deck != null) 'deck': {'name': deck.name, 'cards': deckPayload(deck, byId)},
        'opponent': ?opponent,
        if (question != null && question.trim().isNotEmpty) 'question': question.trim(),
        if (pasted != null && pasted.trim().isNotEmpty) 'pasted': pasted.trim(),
        'history': [
          for (final m in history) {'role': m.fromUser ? 'user' : 'assistant', 'content': m.text},
        ],
      });
      final data = res.data as Map<String, dynamic>;
      return (
        answer: CoachAnswer.fromJson((data['answer'] as Map).cast<String, dynamic>()),
        remaining: (data['remaining'] as num?)?.toInt(),
      );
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
}

class CoachException implements Exception {
  CoachException(this.message);
  final String message;
  @override
  String toString() => message;
}
