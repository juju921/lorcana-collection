import 'package:lorcana_prices/matcher.dart';
import 'package:test/test.dart';

void main() {
  test('associe les noms uniques et départage les réimpressions par set', () {
    final products = [
      const CmProduct(100, 'Elsa - Snow Queen', 1),
      const CmProduct(101, 'Mickey Mouse - Brave Little Tailor', 1),
      const CmProduct(200, 'Stitch - Rock Star', 2),
      const CmProduct(102, 'Belle - Bookworm (V.1)', 1),
      const CmProduct(201, 'Belle - Bookworm (V.2)', 2),
    ];
    final cards = [
      const LcCard('a', 'Elsa - Snow Queen', '1', 42),
      const LcCard('b', 'Mickey Mouse - Brave Little Tailor', '1', 115),
      const LcCard('c', 'Stitch - Rock Star', '2', 23),
      const LcCard('d', 'Belle - Bookworm', '1', 140),
      const LcCard('e', 'Belle - Bookworm', '2', 141),
    ];
    final m = matchProducts(products, cards);
    expect(m['a'], 100);
    expect(m['c'], 200);
    expect(m['d'], 102);
    expect(m['e'], 201);
  });
}
