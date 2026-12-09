import 'package:flutter_test/flutter_test.dart';
import 'package:lorcana_collection/models/lorcana_card.dart';
import 'package:lorcana_collection/widgets/set_grid.dart';

LorcanaCard card(String id, String set, String date) => LorcanaCard.fromJson({
  'id': id,
  'name': id,
  'collector_number': '1',
  'set': {'code': set, 'name': 'Set $set'},
  'set_released_at': date,
  'image_uris': {
    'digital': {'small': 's', 'normal': 'n-$id', 'large': 'l'},
  },
});

void main() {
  test('summarizeSets trie du plus récent et prend la carte la plus chère', () {
    final sets = summarizeSets([
      card('a', '1', '2023-08-18'),
      card('b', '1', '2023-08-18'),
      card('c', '2', '2023-11-17'),
      card('p', 'P1', '2023-09-01'),
    ], priceOf: (id) => {'a': 1.0, 'b': 30.0}[id]);
    expect(sets.map((s) => s.set.code), ['2', 'P1', '1']);
    expect(sets.last.cover?.id, 'b');
    expect(sets.last.cards.length, 2);
    expect(sets[1].isMain, isFalse);
  });
}
