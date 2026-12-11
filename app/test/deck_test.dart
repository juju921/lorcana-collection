import 'package:flutter_test/flutter_test.dart';
import 'package:lorcana_collection/models/deck.dart';
import 'package:lorcana_collection/models/lorcana_card.dart';

LorcanaCard c(String id, String name, String set, List<String> inks,
        {Map<String, String> legal = const {}}) =>
    LorcanaCard(
      id: id,
      name: name,
      setCode: set,
      setName: 'Set $set',
      collectorNumber: '1',
      rarity: 'Common',
      inks: inks,
      legalities: legal,
      setReleasedAt: DateTime(2023 + int.parse(set)),
    );

void main() {
  final old = c('old', 'Elsa', '1', ['Amethyst']);
  final reprint = c('new', 'Elsa', '10', ['Amethyst']);
  final rotated = c('rot', 'Stitch', '2', ['Amber']);
  final recent = c('rec', 'Belle', '12', ['Steel']);
  final ruby = c('ruby', 'Mulan', '11', ['Ruby']);
  final all = [old, reprint, rotated, recent, ruby];
  final byId = {for (final x in all) x.id: x};
  final rules = FormatRules(all);

  test('Core : sets depuis Fabled, plus les réimpressions', () {
    expect(rules.isLegal(recent, DeckFormat.core), isTrue);
    expect(rules.isLegal(old, DeckFormat.core), isTrue); // réimprimée en set 10
    expect(rules.isLegal(rotated, DeckFormat.core), isFalse);
    expect(rules.isLegal(rotated, DeckFormat.infinity), isTrue);
    final banned = c('b', 'X', '12', ['Amber'], legal: {'infinity': 'banned'});
    expect(rules.isLegal(banned, DeckFormat.infinity), isFalse);
  });

  test('statut de légalité pour la fiche', () {
    expect(rules.status(recent, DeckFormat.core), Legality.legal);
    expect(rules.status(rotated, DeckFormat.core), Legality.notLegal);
    final banned = c('b', 'X', '2', ['Amber'], legal: {'core': 'banned'});
    expect(rules.status(banned, DeckFormat.core), Legality.banned);
    expect(rules.status(banned, DeckFormat.infinity), Legality.legal);
    expect(Legality.banned.label, 'Bannie');
  });

  test('vérification : taille, copies, encres, format', () {
    final deck = Deck(id: '1', name: 'Test', cards: {
      'old': 3, 'new': 2, // 5 Elsa au total
      'rot': 1, 'rec': 10, 'ruby': 1,
    });
    final check = DeckCheck.of(deck, byId, rules);
    expect(check.size, 17);
    expect(check.enoughCards, isFalse);
    expect(check.overLimit, {'Elsa': 5, 'Belle': 10});
    expect(check.inks.length, 4);
    expect(check.illegal.map((x) => x.id), ['rot']);
    expect(check.valid, isFalse);
  });

  test('export puis import de liste', () {
    final deck = Deck(id: '1', name: 'Test', cards: {'new': 4, 'rec': 2});
    final text = exportDeck(deck, byId);
    expect(text, '2 Belle\n4 Elsa');
    final (cards, unknown) = parseDeckList('$text\n3x Inconnue', all);
    expect(cards, {'rec': 2, 'new': 4});
    expect(unknown, ['3x Inconnue']);
  });

  test('import duels.ink : en-têtes, variantes de quantité, tirets, noms FR', () {
    const snow = LorcanaCard(
      id: 'snow', name: 'Elsa', version: 'Snow Queen', setCode: '1', setName: 'S1',
      collectorNumber: '42', rarity: 'Rare', nameFr: 'Elsa', versionFr: 'Reine des neiges',
    );
    const genie = LorcanaCard(
      id: 'genie', name: 'Genie', version: "Wonderful Trickster", setCode: '3',
      setName: 'S3', collectorNumber: '1', rarity: 'Rare',
    );
    final cards = [snow, genie];
    final (found, unknown) = parseDeckList("""
Characters (8)
4 Elsa - Snow Queen
2x Genie – Wonderful Trickster
Genie - Wonderful Trickster x2
// Actions
1 Elsa - Reine des neiges
Total: 60
3 Carte Inconnue
""", cards);
    expect(found, {'snow': 5, 'genie': 4});
    expect(unknown, ['3 Carte Inconnue']);
  });

  test('export duels.ink : une ligne par nom, impressions regroupées', () {
    final deck = Deck(id: '1', name: 'T', cards: {'old': 1, 'new': 3, 'rec': 2});
    expect(exportDeck(deck, byId), '2 Belle\n4 Elsa');
  });

  test('import duels.ink en français : numéro set-carte entre parenthèses', () {
    const pepita = LorcanaCard(
      id: 'pep', name: 'Pepita', version: 'Fierce Alebrije', setCode: '14',
      setName: 'S14', collectorNumber: '40', rarity: 'Rare',
    );
    const song = LorcanaCard(
      id: 'song', name: 'Hotter Than Volcano', setCode: '9',
      setName: 'S9', collectorNumber: '201', rarity: 'Rare',
    );
    final (found, unknown) = parseDeckList(
        '4 Pepita - Alebrije vigilante (14-40)\n'
        '4 Plus ardent que le feu des volcans (9-201)\n'
        '2 Carte inconnue (99-1)',
        [pepita, song]);
    expect(found, {'pep': 4, 'song': 4});
    expect(unknown, ['2 Carte inconnue (99-1)']);
  });
}
