import 'dart:convert';

import 'package:http/http.dart' as http;

import '../models/lorcana_card.dart';
import 'price_service.dart';

/// Client de l'API publique Lorcast (sans clé). Doc : https://lorcast.com/docs/api
/// Lorcast demande de limiter le débit et de mettre en cache : on garde les
/// sets et les cartes déjà chargés en mémoire.
class LorcastApi {
  LorcastApi({http.Client? client}) : _client = client ?? http.Client();

  static const _base = 'https://api.lorcast.com/v0';
  final http.Client _client;

  List<LorcanaSet>? _sets;
  Future<List<LorcanaCard>>? _allCards;
  final Map<String, List<LorcanaCard>> _cardsBySet = {};
  final Map<String, LorcanaCard> _cardsById = {};

  LorcanaCard? cachedCard(String id) => _cardsById[id];

  Future<dynamic> _get(String path, [Map<String, String>? query]) async {
    final uri = Uri.parse('$_base$path').replace(queryParameters: query);
    final res = await _client.get(uri);
    if (res.statusCode != 200) {
      throw Exception('Lorcast ${res.statusCode} sur $path');
    }
    return jsonDecode(utf8.decode(res.bodyBytes));
  }

  /// Sets : déduits du fichier de cartes quand il est disponible (aucune
  /// requête de plus), sinon demandés à Lorcast.
  Future<List<LorcanaSet>> sets() async {
    if (_sets != null) return _sets!;
    if (_allCards != null) {
      try {
        final cards = await _allCards!;
        final byCode = <String, LorcanaSet>{};
        for (final c in cards) {
          byCode.putIfAbsent(c.setCode,
              () => LorcanaSet(code: c.setCode, name: c.setName, releasedAt: c.setReleasedAt));
        }
        if (byCode.isNotEmpty) {
          return _sets = byCode.values.toList()
            ..sort((a, b) => (b.releasedAt ?? DateTime(0))
                .compareTo(a.releasedAt ?? DateTime(0)));
        }
      } catch (_) {
        // On essaie Lorcast ci-dessous.
      }
    }
    final json = await _get('/sets') as Map<String, dynamic>;
    final list = (json['results'] as List)
        .map((e) => LorcanaSet.fromJson(e as Map<String, dynamic>))
        .toList()
      ..sort((a, b) => (b.releasedAt ?? DateTime(0))
          .compareTo(a.releasedAt ?? DateTime(0)));
    return _sets = list;
  }

  Future<List<LorcanaCard>> cardsOfSet(String setCode) async {
    final cached = _cardsBySet[setCode];
    if (cached != null) return cached;
    final json = await _get('/sets/$setCode/cards') as List;
    final cards = _remember(json);
    return _cardsBySet[setCode] = cards;
  }

  /// Toutes les cartes. On lit d'abord le fichier préparé chaque jour par le
  /// script de prix (une seule requête), sinon on charge les sets un par un.
  Future<List<LorcanaCard>> allCards() => _allCards ??= _loadAllCards();

  Future<List<LorcanaCard>> _loadAllCards() async {
    try {
      final res = await _client
          .get(Uri.parse('${PriceService.baseUrl}/cards.json'));
      if (res.statusCode == 200) {
        final json =
            jsonDecode(utf8.decode(res.bodyBytes)) as Map<String, dynamic>;
        final cards = _remember(json['cards'] as List);
        if (cards.isNotEmpty) return cards;
      }
    } catch (_) {
      // On passe au chargement set par set.
    }
    final all = <LorcanaCard>[];
    final json = await _get('/sets') as Map<String, dynamic>;
    final lorcastSets = (json['results'] as List)
        .map((e) => LorcanaSet.fromJson(e as Map<String, dynamic>));
    for (final set in lorcastSets) {
      all.addAll(await cardsOfSet(set.code));
    }
    return all;
  }

  Future<List<LorcanaCard>> search(String query) async {
    if (query.trim().isEmpty) return const [];
    final json = await _get('/cards/search', {'q': query.trim()})
        as Map<String, dynamic>;
    return _remember(json['results'] as List);
  }

  /// Charge les cartes manquantes (pour la collection) via la recherche par id.
  Future<LorcanaCard?> card(String id) async {
    final cached = _cardsById[id];
    if (cached != null) return cached;
    final json = await _get('/cards/search', {'q': 'id:$id'})
        as Map<String, dynamic>;
    final found = _remember(json['results'] as List);
    return found.isEmpty ? null : found.first;
  }

  List<LorcanaCard> _remember(List raw) {
    final cards = raw
        .map((e) => LorcanaCard.fromJson(e as Map<String, dynamic>))
        .toList();
    for (final c in cards) {
      _cardsById[c.id] = c;
    }
    return cards;
  }
}
