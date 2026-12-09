import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/price_alert.dart';

/// Alertes de prix, enregistrées sur l'appareil.
class AlertStore extends ChangeNotifier {
  static const _key = 'price_alerts_v1';

  final Map<String, PriceAlert> _alerts = {};
  SharedPreferences? _prefs;

  List<PriceAlert> get alerts => _alerts.values.toList();
  PriceAlert? alertOf(String cardId) => _alerts[cardId];

  Future<void> load() async {
    _prefs = await SharedPreferences.getInstance();
    final raw = _prefs!.getString(_key);
    if (raw != null) {
      for (final e in jsonDecode(raw) as List) {
        final a = PriceAlert.fromJson(e as Map<String, dynamic>);
        _alerts[a.cardId] = a;
      }
    }
    notifyListeners();
  }

  void set(PriceAlert alert) {
    _alerts[alert.cardId] = alert;
    _save();
  }

  void remove(String cardId) {
    _alerts.remove(cardId);
    _save();
  }

  /// Repart du prix actuel : l'alerte se redéclenchera à la prochaine hausse.
  void rebase(String cardId, double price) {
    final a = _alerts[cardId];
    if (a == null) return;
    _alerts[cardId] = a.copyWith(basePrice: price);
    _save();
  }

  void _save() {
    _prefs?.setString(
      _key,
      jsonEncode(_alerts.values.map((a) => a.toJson()).toList()),
    );
    notifyListeners();
  }
}
