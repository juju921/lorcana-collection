import 'package:flutter_test/flutter_test.dart';
import 'package:lorcana_collection/models/card_filter.dart';
import 'package:lorcana_collection/models/lorcana_card.dart';

LorcanaCard card(String id, String name,
        {String set = '1',
        String num = '1',
        String rarity = 'Common',
        List<String> inks = const ['Amber'],
        int cost = 1,
        List<String> types = const ['Character']}) =>
    LorcanaCard(
      id: id,
      name: name,
      setCode: set,
      setName: 'Set $set',
      collectorNumber: num,
      rarity: rarity,
      inks: inks,
      cost: cost,
      types: types,
      setReleasedAt: DateTime(2023 + int.parse(set)),
    );

void main() {
  final cards = [
    card('a', 'Elsa', set: '1', num: '42', rarity: 'Legendary', inks: ['Amethyst'], cost: 8),
    card('b', 'Stitch', set: '2', num: '3', cost: 2),
    card('c', 'Be Prepared', set: '1', num: '128', inks: ['Ruby'], cost: 7, types: ['Action']),
    card('d', 'Belle', set: '3', num: '9', inks: ['Amber', 'Steel'], cost: 10),
  ];
  final prices = {'a': 25.0, 'b': 0.1, 'd': 3.0};
  final owned = {'b': 2};

  List<String> run(CardFilter f) => f
      .apply(cards,
          priceOf: (id) => prices[id], quantityOf: (id) => owned[id] ?? 0)
      .map((c) => c.id)
      .toList();

  test('sans filtre : toutes les cartes, triées par set puis numéro', () {
    expect(run(CardFilter()), ['a', 'c', 'b', 'd']);
  });

  test('filtres combinés', () {
    expect(run(CardFilter()..sets.add('1')), ['a', 'c']);
    expect(run(CardFilter()..inks.add('Steel')), ['d']); // carte bicolore
    expect(run(CardFilter()..costs.add(9)), ['d']); // 9+
    expect(run(CardFilter()..types.add('Action')), ['c']);
    expect(run(CardFilter()..rarities.add('Legendary')), ['a']);
    expect(run(CardFilter()..owned = OwnedFilter.owned), ['b']);
    expect(run(CardFilter()..owned = OwnedFilter.missing), ['a', 'c', 'd']);
    expect(run(CardFilter()..query = 'bel'), ['d']);
  });

  test('tri par prix, cartes sans prix à la fin', () {
    expect(run(CardFilter()..sort = CardSort.priceDesc), ['a', 'd', 'b', 'c']);
    expect(run(CardFilter()..sort = CardSort.priceAsc), ['b', 'd', 'a', 'c']);
  });
}
