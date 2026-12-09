import 'package:flutter_test/flutter_test.dart';
import 'package:lorcana_collection/models/price_alert.dart';

void main() {
  test('une alerte se déclenche au seuil, la plus forte hausse en premier', () {
    final alerts = [
      PriceAlert(cardId: 'a', basePrice: 10, percent: 20), // seuil 12
      PriceAlert(cardId: 'b', basePrice: 10, percent: 50), // seuil 15
      PriceAlert(cardId: 'c', basePrice: 4, percent: 20, foil: true),
      PriceAlert(cardId: 'd', basePrice: 4), // pas de prix
    ];
    final prices = {'a': 12.5, 'b': 14.0, 'c-foil': 8.0, 'c': 4.0};
    final hits = triggeredAlerts(
      alerts,
      (id, {required foil}) => prices[foil ? '$id-foil' : id],
    );
    expect(hits.map((h) => h.alert.cardId), ['c', 'a']);
    expect(hits.first.change, closeTo(1.0, 1e-9));
  });

  test('une alerte survit à un aller-retour JSON', () {
    final a = PriceAlert(cardId: 'x', basePrice: 3.5, percent: 50, foil: true);
    final b = PriceAlert.fromJson(a.toJson());
    expect(b.targetPrice, closeTo(5.25, 1e-9));
    expect(b.foil, isTrue);
  });
}
