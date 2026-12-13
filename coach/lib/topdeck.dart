import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

/// Client de l'API publique de TopDeck.gg (https://topdeck.gg/docs/tournaments-v2).
///
/// Conditions (https://topdeck.gg/developer-terms) :
/// - clé gratuite à créer sur https://topdeck.gg/developers, envoyée dans
///   l'en-tête `Authorization` ;
/// - le scraping du site est interdit (§7) : on passe uniquement par l'API ;
/// - crédit visible avec un lien vers TopDeck.gg là où les données sont
///   montrées (§6.1) ;
/// - pas de revente des données, ni de profilage des joueurs (§7) ;
/// - ne garder que ce dont l'application a besoin (§8.2).
///
/// Limites : 5 requêtes / minute sur `POST /v2/tournaments` (recherche en
/// masse), 50 / minute sur les lectures d'un tournoi. On reste en dessous
/// avec une pause entre deux appels et on respecte `Retry-After` sur un 429.
class TopDeck {
  TopDeck(this.apiKey, {http.Client? client, Duration? bulkInterval})
    : _http = client ?? http.Client(),
      _bulkInterval = bulkInterval ?? const Duration(seconds: 13);

  static const base = 'https://topdeck.gg/api';
  static const userAgent = 'lorcana-collection-meta-engine/0.1';

  /// Nom du jeu côté TopDeck (non sensible à la casse).
  static const game = 'Lorcana';

  final String apiKey;
  final http.Client _http;
  final Duration _bulkInterval;
  DateTime _lastBulk = DateTime.fromMillisecondsSinceEpoch(0);

  /// Colonnes du classement demandées à l'API. Pas de `name` : on n'a pas
  /// besoin du nom des joueurs, seulement de leur identifiant TopDeck, que
  /// l'import remplace par un pseudonyme.
  static const standingColumns = [
    'id',
    'decklist',
    'wins',
    'losses',
    'draws',
    'byes',
    'winsSwiss',
    'lossesSwiss',
    'winsBracket',
    'lossesBracket',
  ];

  /// Tournois terminés entre [start] et [end] (`POST /v2/tournaments`), avec
  /// classements, decklists et rondes.
  Future<List<Map>> tournaments({
    required String format,
    required DateTime start,
    required DateTime end,
    int? participantMin,
  }) async {
    final body = {
      'game': game,
      'format': format,
      'start': start.millisecondsSinceEpoch ~/ 1000,
      'end': end.millisecondsSinceEpoch ~/ 1000,
      if (participantMin != null) 'participantMin': participantMin,
      'columns': standingColumns,
      'rounds': true,
      'tables': ['table', 'players', 'winner', 'status'],
      'players': ['id'],
    };
    final json = await _post('/v2/tournaments', body);
    if (json is List) return json.whereType<Map>().toList();
    throw HttpException('Réponse inattendue de TopDeck : ${json.runtimeType}');
  }

  Future<Object?> _post(String path, Map<String, Object?> body) async {
    for (var attempt = 0; ; attempt++) {
      final wait = _bulkInterval - DateTime.now().difference(_lastBulk);
      if (!wait.isNegative) await Future.delayed(wait);
      _lastBulk = DateTime.now();
      final res = await _http.post(
        Uri.parse('$base$path'),
        headers: {
          'Authorization': apiKey,
          'Content-Type': 'application/json',
          'Accept': 'application/json',
          'User-Agent': userAgent,
        },
        body: jsonEncode(body),
      );
      if ((res.statusCode == 429 || res.statusCode >= 500) && attempt < 4) {
        final retry = int.tryParse(res.headers['retry-after'] ?? '') ?? 60 * (attempt + 1);
        stdout.writeln('  TopDeck HTTP ${res.statusCode}, pause de ${retry}s');
        await Future.delayed(Duration(seconds: retry));
        continue;
      }
      if (res.statusCode == 401 || res.statusCode == 403) {
        throw HttpException('Clé TopDeck refusée (HTTP ${res.statusCode}) : ${res.body}');
      }
      if (res.statusCode != 200) {
        throw HttpException('HTTP ${res.statusCode} sur $path : ${res.body}');
      }
      return jsonDecode(utf8.decode(res.bodyBytes));
    }
  }
}
