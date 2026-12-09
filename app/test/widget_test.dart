import 'package:flutter_test/flutter_test.dart';
import 'package:lorcana_collection/models/collection_entry.dart';
import 'package:lorcana_collection/models/lorcana_card.dart';

void main() {
  test('LorcanaCard lit le format Lorcast', () {
    final card = LorcanaCard.fromJson({
      'id': 'crd_1',
      'name': 'Elsa',
      'version': 'Snow Queen',
      'collector_number': '42',
      'rarity': 'Legendary',
      'set': {'code': '1', 'name': 'The First Chapter'},
      'image_uris': {
        'digital': {'small': 's.avif', 'normal': 'n.avif', 'large': 'l.avif'}
      },
    });
    expect(card.fullName, 'Elsa - Snow Queen');
    expect(card.setCode, '1');
    expect(card.imageLarge, 'l.avif');
  });

  test('CollectionEntry survit à un aller-retour JSON', () {
    final entry = CollectionEntry(
        cardId: 'crd_1', foil: true, condition: CardCondition.good, quantity: 3);
    final back = CollectionEntry.fromJson(entry.toJson());
    expect(back.key, entry.key);
    expect(back.quantity, 3);
  });
}
