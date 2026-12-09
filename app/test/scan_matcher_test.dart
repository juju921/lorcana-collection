import 'package:flutter_test/flutter_test.dart';
import 'package:lorcana_collection/models/lorcana_card.dart';
import 'package:lorcana_collection/models/scan_matcher.dart';

LorcanaCard c(String id, String name, String version, String set, String num) =>
    LorcanaCard(
      id: id,
      name: name,
      version: version,
      setCode: set,
      setName: 'Set $set',
      collectorNumber: num,
      rarity: 'Common',
    );

void main() {
  final cards = [
    c('a', 'Elsa', 'Snow Queen', '1', '42'),
    c('b', 'Elsa', 'Spirit of Winter', '1', '207'),
    c('c', 'Stitch', 'Rock Star', '7', '123'),
    c('d', 'Mickey Mouse', 'True Friend', 'P1', '5'),
  ];
  final m = ScanMatcher(cards);

  test('lit le bas de carte, quelle que soit la langue', () {
    final r = m.match('ELSA\nREINE DES NEIGES\nblabla\n123/204 • FR • 7');
    expect(r.exact, isTrue);
    expect(r.candidates.single.id, 'c');
    expect(r.language, 'FR');
  });

  test('tolère un OCR imparfait sur les séparateurs', () {
    expect(m.match('42/204 . EN . 1').candidates.single.id, 'a');
    expect(m.match('5 / 10 · EN · P1').candidates.single.id, 'd');
  });

  test('sinon, compare le nom', () {
    final r = m.match('Elsa\nSpirit of Winter\nShift 6');
    expect(r.exact, isFalse);
    expect(r.candidates.first.id, 'b');
  });

  test('saisie rapide set-numéro', () {
    expect(m.quickEntry('7-123')?.id, 'c');
    expect(m.quickEntry('p1 5')?.id, 'd');
    expect(m.quickEntry('7-999'), isNull);
  });

  test('propose les autres versions de la carte lue', () {
    final withReprint = ScanMatcher([
      ...cards,
      c('e', 'Stitch', 'Rock Star', '9', '88'),
    ]);
    final r = withReprint.match('123/204 • FR • 7');
    expect(r.exact, isTrue);
    expect(r.candidates.map((x) => x.id), ['c', 'e']);
  });

  test('accepte des points mal lus dans le bas de carte', () {
    expect(m.match('123/204 e FR - 7').candidates.first.id, 'c');
    expect(m.match('123/204 ,, FR ,, 7').exact, isTrue);
  });

  test('numéro seul : propose les cartes portant ce numéro', () {
    final r = m.match('ROCK STAR\n123/204');
    expect(r.exact, isFalse);
    expect(r.candidates.map((x) => x.id), ['c']);
    final r2 = m.match('blabla 42/204 texte illisible');
    expect(r2.candidates.map((x) => x.id), ['a']);
  });
}
