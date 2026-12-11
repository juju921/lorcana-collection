import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:lorcana_collection/models/coach.dart';
import 'package:lorcana_collection/models/lorcana_card.dart';

LorcanaCard c(String id, String name, String version, String set) => LorcanaCard(
      id: id,
      name: name,
      version: version,
      setCode: set,
      setName: 'Set $set',
      collectorNumber: '1',
      rarity: 'Common',
      setReleasedAt: DateTime(2023 + int.parse(set)),
    );

void main() {
  test('lit le méta calculé par coach/', () {
    final meta = CoachMeta.fromJson({
      'updatedAt': '2026-12-10T06:45:00Z',
      'format': 'core',
      'days': 90,
      'decks': 120,
      'tournaments': [{}, {}],
      'archetypes': [
        {
          'name': 'Emerald Steel Evasive',
          'inks': ['Emerald', 'Steel'],
          'share': 16.8,
          'decks': 40,
          'winrate': 53.2,
          'top8': 9,
          'weightedWinrate': 55.1,
          'byTier': {
            'major': {'decks': 10, 'wins': 40, 'losses': 30, 'top8': 4},
          },
          'coreCards': [
            {'name': 'Elsa - Snow Queen', 'avgQty': 4, 'playRate': 95},
          ],
          'sampleDecks': [
            {
              'rank': 1,
              'players': 64,
              'cards': [
                {'name': 'Elsa - Snow Queen', 'qty': 4},
              ],
            },
          ],
        },
      ],
      'tiers': {'major': 3, 'qualifier': 10, 'local': 53},
      'matchups': {
        'Emerald Steel Evasive': {
          'Amber Sapphire': {'wins': 6, 'losses': 4},
        },
      },
    });
    expect(meta.tournamentCount, 2);
    final a = meta.archetypes.single;
    expect(a.tier, 'S');
    expect(a.weightedWinrate, 55.1);
    expect(a.byTier[EventTier.major]!.winrate, closeTo(57.1, 0.1));
    expect(a.byTier[EventTier.local], isNull);
    expect(meta.tournamentsByTier[EventTier.major], 3);
    expect(a.coreCards.single.playRate, 95);
    expect(a.sampleDecks.single.listText, '4 Elsa - Snow Queen');
    expect(meta.matchup('Emerald Steel Evasive', 'Amber Sapphire')!.winrate, 60);
    expect(meta.matchup('Amber Sapphire', 'Emerald Steel Evasive'), isNull);
  });

  test('lit une réponse du coach', () {
    final a = CoachAnswer.fromJson({
      'title': 'Contre Amber Sapphire',
      'summary': 'Joue vite.',
      'verdict': 'favorable',
      'sections': [
        {'title': 'Plan de jeu', 'items': ['Tour 1 : encre une carte lente']},
      ],
      'mulligan': {'keep': ['Elsa - Snow Queen'], 'toss': [], 'notes': 'Garde tes 1 et 2 coûts.'},
      'deckChanges': [
        {'action': 'add', 'qty': 2, 'card': 'Belle - Inventor', 'reason': 'Plus de pioche'},
      ],
      'basis': 'Déduit des listes.',
    });
    expect(a.verdictLabel, 'Matchup favorable');
    expect(a.hasMulligan, isTrue);
    expect(a.deckChanges.single.add, isTrue);
    expect(a.asHistory, contains('+2 Belle - Inventor'));
  });

  test('applique les changements conseillés au deck', () {
    final all = [
      c('elsa1', 'Elsa', 'Snow Queen', '9'),
      c('elsa2', 'Elsa', 'Snow Queen', '11'),
      c('belle', 'Belle', 'Inventor', '10'),
    ];
    final cards = {'elsa1': 2, 'elsa2': 2};
    final unknown = applyDeckChanges(cards, [
      DeckChange(add: false, qty: 3, card: 'Elsa - Snow Queen', reason: ''),
      DeckChange(add: true, qty: 2, card: 'Belle - Inventor', reason: ''),
      DeckChange(add: true, qty: 1, card: 'Carte inconnue', reason: ''),
    ], all);
    expect(unknown, ['Carte inconnue']);
    expect(cards.values.fold(0, (a, b) => a + b), 3);
    expect(cards['belle'], 2);
  });

  group('Progression', () {
    test('drawHand tire n cartes sans dépasser les exemplaires', () {
      final hand = drawHand({'a': 4, 'b': 2, 'c': 1}, 7, Random(1));
      expect(hand, hasLength(7));
      expect(hand.where((c) => c == 'a'), hasLength(4));
      expect(hand.where((c) => c == 'b'), hasLength(2));
      expect(hand.where((c) => c == 'c'), hasLength(1));
      expect(drawHand({'a': 2}, 7, Random(1)), hasLength(2));
    });

    test('DrillResult borne la note', () {
      final r = DrillResult.fromJson({'score': 14, 'keep': ['A'], 'toss': null});
      expect(r.score, 10);
      expect(r.keep, ['A']);
      expect(r.toss, isEmpty);
    });

    test('Scenario borne la meilleure option', () {
      final s = Scenario.fromJson({
        'title': 'T',
        'options': ['x', 'y'],
        'best': 5,
      });
      expect(s.best, 1);
      expect(s.hand, isEmpty);
    });

    test('Lesson ignore les questions sans option', () {
      final l = Lesson.fromJson({
        'title': 'L',
        'sections': [
          {'title': 'S', 'items': ['i1', 'i2']},
        ],
        'quiz': [
          {'question': 'Q1', 'options': ['a', 'b'], 'answer': 1, 'explanation': 'E'},
          {'question': 'Q2', 'options': []},
        ],
      });
      expect(l.sections.single.items, ['i1', 'i2']);
      expect(l.quiz, hasLength(1));
      expect(l.quiz.single.answer, 1);
    });

    test('lessonTopics ajoute les decks du méta', () {
      expect(lessonTopics(null), hasLength(6));
    });
  });
}
