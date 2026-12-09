import 'package:flutter_test/flutter_test.dart';
import 'package:lorcana_collection/models/card_price.dart';
import 'package:lorcana_collection/models/market_movers.dart';

void main() {
  test('marketMovers trie les hausses et les baisses et ignore les petits prix', () {
    final m = marketMovers({
      'a': const CardPrice(trend: 12, avg30: 10), // +20 %
      'b': const CardPrice(trend: 5, avg30: 4), // +25 %
      'c': const CardPrice(trend: 8, avg30: 10), // -20 %
      'd': const CardPrice(trend: 0.5, avg30: 0.2), // trop bon marché
      'e': const CardPrice(trend: 10), // pas de moyenne
    });
    expect(m.up.map((x) => x.cardId), ['b', 'a']);
    expect(m.down.map((x) => x.cardId), ['c']);
    expect(m.down.first.change, closeTo(-0.2, 1e-9));
  });
}
