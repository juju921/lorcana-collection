import 'package:lorcana_prices/displays.dart';
import 'package:test/test.dart';

void main() {
  const groups = [
    TcgGroup(22937, 'The First Chapter', '1'),
    TcgGroup(24348, 'Fabled', '9'),
    TcgGroup(23528, "Illumineer's Quest: Deep Trouble", 'Q1'),
    TcgGroup(23234, 'Disney Lorcana Promo Cards', 'DLPC'),
  ];

  test('associe un set par son code, puis par son nom', () {
    expect(groupForSet('9', 'Fabled', groups)?.groupId, 24348);
    expect(groupForSet('Q1', 'Deep Trouble', groups)?.groupId, 23528);
    expect(groupForSet('X', 'The First Chapter', groups)?.groupId, 22937);
    expect(groupForSet('P9', 'Inconnu', groups), isNull);
  });

  test('choisit la boîte de boosters, pas le carton', () {
    const products = [
      TcgProduct(1, 'Elsa - Snow Queen', 'a_200w.jpg'),
      TcgProduct(2, 'Disney Lorcana: Fabled Booster Box Case', 'b_200w.jpg'),
      TcgProduct(3, 'Disney Lorcana: Fabled Booster Pack', 'c_200w.jpg'),
      TcgProduct(4, 'Disney Lorcana: Fabled Booster Box', 'd_200w.jpg'),
    ];
    expect(displayProduct(products)?.productId, 4);
    expect(displayProduct(products.sublist(0, 3))?.productId, 3);
    expect(displayProduct(products.sublist(0, 2)), isNull);
  });

  test('image en grand format', () {
    expect(
      largeImage('https://tcgplayer-cdn.tcgplayer.com/product/645298_200w.jpg'),
      'https://tcgplayer-cdn.tcgplayer.com/product/645298_in_1000x1000.jpg',
    );
  });

  test('empreinte du contenu', () {
    expect(contentHash([1, 2, 3]), contentHash([1, 2, 3]));
    expect(contentHash([1, 2, 3]), isNot(contentHash([1, 2, 4])));
    expect(contentHash([]), hasLength(8));
  });
}
