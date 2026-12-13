import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:lorcana_collection/data/rules_lessons.dart';
import 'package:lorcana_collection/models/coach.dart';
import 'package:lorcana_collection/models/deck.dart';
import 'package:lorcana_collection/models/deck_doctor.dart';
import 'package:lorcana_collection/models/lorcana_card.dart';
import 'package:lorcana_collection/models/matchup_coach.dart';

LorcanaCard card(String id,
        {int cost = 2,
        bool inkwell = true,
        String ink = 'Amber',
        List<String> types = const ['Character'],
        String? text,
        int? strength = 2,
        int? willpower = 3,
        int? lore = 1,
        String? version}) =>
    LorcanaCard(
      id: id,
      name: 'Card $id',
      version: version,
      setCode: '10',
      setName: 'Set',
      collectorNumber: '1',
      rarity: 'Common',
      cost: cost,
      inkwell: inkwell,
      inks: [ink],
      types: types,
      text: text,
      strength: types.contains('Character') ? strength : null,
      willpower: types.contains('Character') ? willpower : null,
      lore: types.contains('Character') ? lore : null,
    );

/// Deck correct de 60 cartes : courbe, encre, pioche et retrait.
(Deck, Map<String, LorcanaCard>) goodDeck() {
  final cards = <LorcanaCard>[
    for (var i = 0; i < 4; i++) card('one$i', cost: 1, lore: 2),
    for (var i = 0; i < 4; i++) card('two$i', cost: 2, lore: 2),
    for (var i = 0; i < 3; i++) card('three$i', cost: 3, lore: 2, strength: 3),
    card('draw', cost: 3, types: const ['Action'], text: 'Draw 2 cards.'),
    card('ban', cost: 4, types: const ['Action'], text: 'Banish chosen character.'),
    card('dmg', cost: 3, types: const ['Action'], text: 'Deal 3 damage to chosen character.', inkwell: false),
    card('big', cost: 5, lore: 3, strength: 5, willpower: 5),
  ];
  final deck = Deck(id: 'd', name: 'Test', cards: {for (final c in cards) c.id: 4});
  return (deck, {for (final c in cards) c.id: c});
}

void main() {
  test('lecture des cartes : mots-clés, pioche, retrait', () {
    final c = card('e', text: 'Evasive (Only characters with Evasive can challenge this character.)');
    expect(c.hasKeyword('Evasive'), isTrue);
    expect(c.hasKeyword('Ward'), isFalse);
    expect(card('d', text: 'When you play this character, you may draw a card.').draws, isTrue);
    expect(card('r', text: 'Banish chosen item.').removes, isTrue);
    expect(card('h', text: "Return chosen character to their player's hand.").removes, isTrue);
    expect(card('s', text: 'Singer 5 (This character counts as cost 5 to sing songs.)').singerValue, 5);
  });

  test('un deck correct a une bonne note et des points forts', () {
    final (deck, byId) = goodDeck();
    final report = analyzeDeck(deck, byId, FormatRules(byId.values.toList()));
    expect(report.stats.size, 60);
    expect(report.advice.where((a) => a.level == AdviceLevel.blocking), isEmpty);
    expect(report.strengths, isNotEmpty);
    expect(report.score, greaterThanOrEqualTo(70));
    expect(report.keepCards.first.cost, 1);
  });

  test('un deck trop petit, lent et peu encrable est signalé', () {
    final cards = [
      for (var i = 0; i < 8; i++) card('x$i', cost: 7, inkwell: false),
    ];
    final deck = Deck(id: 'd', name: 'Lent', cards: {for (final c in cards) c.id: 4});
    final report = analyzeDeck(deck, {for (final c in cards) c.id: c}, null);
    final titles = report.advice.map((a) => a.title).join(' | ');
    expect(titles, contains('Il manque 28 carte(s)'));
    expect(titles, contains('encrables'));
    expect(titles, contains('Début de partie lent'));
    expect(titles, contains('cartes chères'));
    expect(report.score, lessThan(50));
    expect(report.style, DeckStyle.control);
  });

  test('plus de 2 encres et plus de 4 exemplaires sont bloquants', () {
    final a = card('a', ink: 'Amber'), b = card('b', ink: 'Ruby'), c = card('c', ink: 'Steel');
    final byId = {for (final x in [a, b, c]) x.id: x};
    final deck = Deck(id: 'd', name: 'X', cards: {'a': 5, 'b': 1, 'c': 1});
    final report = analyzeDeck(deck, byId, FormatRules(byId.values.toList()));
    final blocking = report.advice.where((x) => x.level == AdviceLevel.blocking).map((x) => x.title);
    expect(blocking, contains('3 encres utilisées'));
    expect(blocking, contains('Card a : 5 exemplaires'));
  });

  test('probabilités de main de départ', () {
    expect(chanceAtLeastOne(60, 0, 7), 0);
    expect(chanceAtLeastOne(60, 60, 7), 1);
    // 4 exemplaires dans 60 cartes, main de 7 : environ 39,9 %.
    expect(chanceAtLeastOne(60, 4, 7), closeTo(0.399, 0.002));
    expect(chanceWithMulligan(60, 4, 7), greaterThan(chanceAtLeastOne(60, 4, 7)));
  });

  test('jugement d\'une main de départ', () {
    final good = [
      for (var i = 0; i < 4; i++) card('i$i', cost: i + 1),
      card('n1', cost: 2, inkwell: false),
      card('n2', cost: 3, inkwell: false),
      card('n3', cost: 4, inkwell: false),
    ];
    expect(judgeHand(good).keep, isTrue);
    final bad = [for (var i = 0; i < 7; i++) card('h$i', cost: 7, inkwell: i < 2)];
    final v = judgeHand(bad);
    expect(v.keep, isFalse);
    expect(v.putBack, isNotEmpty);
    final (deck, byId) = goodDeck();
    final hand = drawOpeningHand(DeckStats.of(deck, byId), Random(1));
    expect(hand, hasLength(7));
  });

  test('fiabilité : pas de verdict sous le seuil, intervalle de Wilson', () {
    final few = WinrateEvidence(9, 3);
    expect(few.reliability, Reliability.insufficient);
    expect(few.verdict, 'indecis');
    expect(few.summary, contains('Données insuffisantes'));
    // 58 % sur 120 matchs : l'intervalle contient 50 %, pas de conclusion.
    expect(WinrateEvidence(70, 50).verdict, 'indecis');
    // 55 % sur 900 matchs : l'intervalle exclut 50 %.
    expect(WinrateEvidence(495, 405).verdict, 'favorable');
    expect(WinrateEvidence(495, 405).reliability, Reliability.good);
    final (lo, hi) = wilsonInterval(50, 100);
    expect(lo, closeTo(40.4, 0.2));
    expect(hi, closeTo(59.6, 0.2));
  });

  test('matchup : archétype proche, menaces, mulligan et sources', () {
    final (deck, byId) = goodDeck();
    final threat = card('t', cost: 3, ink: 'Ruby', willpower: 3, lore: 2,
        text: 'Evasive (Only characters with Evasive can challenge this character.)');
    final oppCheap = card('o', cost: 1, ink: 'Ruby');
    final all = [...byId.values, threat, oppCheap];
    final mine = Archetype(
      name: 'Ambre mono',
      inks: const ['Amber'],
      share: 10,
      decks: 40,
      coreCards: [MetaCard('Card one0', 4, playRate: 100), MetaCard('Card two0', 4, playRate: 90)],
    );
    final opp = Archetype(
      name: 'Rubis aggro',
      inks: const ['Ruby'],
      share: 12,
      decks: 50,
      coreCards: [MetaCard('Card t', 4, playRate: 100), MetaCard('Card o', 4, playRate: 100)],
    );
    final meta = CoachMeta(
      format: 'core',
      days: 90,
      deckCount: 90,
      tournamentCount: 12,
      archetypes: [mine, opp],
      matchups: {
        'Ambre mono': {'Rubis aggro': const MatchupRecord(10, 4)},
      },
    );
    final report = analyzeDeck(deck, byId, null);
    final found = closestArchetype(report.stats, meta);
    expect(found?.$1.name, 'Ambre mono');

    final plan = planMatchup(
      mine: report,
      opponent: Opponent.archetype(opp),
      byFullName: cardsByFullName(all),
      meta: meta,
      myArchetype: found!.$1,
    );
    // 14 matchs : trop peu pour conclure.
    expect(plan.evidence!.reliability, Reliability.insufficient);
    expect(plan.weaknesses.join(), isNot(contains('En tournoi')));
    expect(plan.opponentFaster, isTrue);
    expect(plan.threats.first.card.id, 't');
    // L'Insaisissable n'est géré que par les actions de retrait.
    expect(plan.threats.first.answers.every((c) => !c.isCharacter), isTrue);
    expect(plan.keep, isNotEmpty);
    expect(plan.basis.join(' '), contains('14 matchs'));

    final generic = planMatchup(
      mine: report,
      opponent: Opponent.inks(const ['Steel', 'Sapphire']),
      byFullName: cardsByFullName(all),
    );
    expect(generic.evidence, isNull);
    expect(generic.opponent.name, 'Acier / Saphir');
    expect(generic.plan.where((p) => p.startsWith('Acier')), isNotEmpty);
  });

  test('copie hors ligne des cartes : aller-retour', () {
    final c = card('z', text: 'Ward', version: 'Snow Queen');
    final back = LorcanaCard.fromJson(c.toCacheJson());
    expect(back.fullName, c.fullName);
    expect(back.cost, c.cost);
    expect(back.inkwell, c.inkwell);
    expect(back.types, c.types);
    expect(back.inks, c.inks);
    expect(back.text, c.text);
    expect(back.lore, c.lore);
  });

  test('chaque question du tutoriel a une bonne réponse valide', () {
    for (final l in rulesLessons) {
      expect(l.quiz, isNotEmpty, reason: l.title);
      for (final q in l.quiz) {
        expect(q.correct, inInclusiveRange(0, q.answers.length - 1), reason: q.question);
      }
    }
  });
}
