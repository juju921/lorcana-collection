import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../models/card_price.dart';

/// Lit les prix en euros produits chaque jour par le script `prices/`
/// (fichier de prix public de Cardmarket, associé aux cartes Lorcast).
///
/// Par défaut, les fichiers sont lus dans le stockage public Supabase du
/// projet ; on peut changer l'adresse au build :
///   flutter run --dart-define=PRICES_BASE_URL=https://exemple.com/prices
class PriceService extends ChangeNotifier {
  PriceService({http.Client? client}) : _client = client ?? http.Client();

  static const baseUrl = String.fromEnvironment('PRICES_BASE_URL',
      defaultValue:
          'https://djwlzctjoxfclzjcenrm.supabase.co/storage/v1/object/public/prices');
  final http.Client _client;

  Map<String, CardPrice> _prices = {};
  final Map<String, Map<String, List<PricePoint>>> _historyBySet = {};
  DateTime? updatedAt;
  String? error;

  bool get configured => baseUrl.isNotEmpty;
  CardPrice? priceOf(String cardId) => _prices[cardId];
  Map<String, CardPrice> get all => _prices;

  Future<void> load() async {
    if (!configured) {
      error = 'Source des prix non configurée (PRICES_BASE_URL).';
      notifyListeners();
      return;
    }
    try {
      final res = await _client.get(Uri.parse('$baseUrl/latest.json'));
      if (res.statusCode != 200) throw Exception('HTTP ${res.statusCode}');
      final json = jsonDecode(utf8.decode(res.bodyBytes)) as Map<String, dynamic>;
      updatedAt = DateTime.tryParse('${json['updatedAt']}');
      _prices = (json['prices'] as Map<String, dynamic>).map(
        (k, v) => MapEntry(k, CardPrice.fromJson(v as Map<String, dynamic>)),
      );
      error = null;
    } catch (e) {
      error = 'Impossible de charger les prix : $e';
    }
    notifyListeners();
  }

  /// Historique du prix tendance d'une carte (un point par jour).
  Future<List<PricePoint>> history(String setCode, String cardId) async {
    if (!configured) return const [];
    var set = _historyBySet[setCode];
    if (set == null) {
      try {
        final res =
            await _client.get(Uri.parse('$baseUrl/history/$setCode.json'));
        if (res.statusCode != 200) return const [];
        final json =
            jsonDecode(utf8.decode(res.bodyBytes)) as Map<String, dynamic>;
        set = json.map((id, points) => MapEntry(
              id,
              (points as List)
                  .map((p) => PricePoint(
                        DateTime.parse(p[0] as String),
                        (p[1] as num).toDouble(),
                        p.length > 2 ? (p[2] as num?)?.toDouble() : null,
                      ))
                  .toList(),
            ));
        _historyBySet[setCode] = set;
      } catch (_) {
        return const [];
      }
    }
    return set[cardId] ?? const [];
  }
}
