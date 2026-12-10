import 'package:lorcana_coach/meta.dart';
import 'package:test/test.dart';

void main() {
  test('lit une decklist sous plusieurs formes', () {
    final d = TournamentDeck.fromJson({
      'rank': 1,
      'wins': 6,
      'losses': 1,
      'player': {'id': 'p1', 'name': 'Alice'},
      'archetype': {'name': 'Emerald Steel Evasive'},
      'cards': [
        {'name': 'Elsa', 'version': 'Snow Queen', 'quantity': 4},
        {'card': {'fullName': 'Mickey Mouse - Brave Little Tailor'}, 'qty': 2},
      ],
    }, tournament: 'CCQ Paris', players: 64)!;
    expect(d.archetype, 'Emerald Steel Evasive');
    expect(d.player, 'Alice');
    expect(d.playerId, 'p1');
    expect(d.cards.first.name, 'Elsa - Snow Queen');
    expect(d.cards.last.qty, 2);
    expect(d.top8, isTrue);
  });

  test('archétype par défaut : les encres', () {
    final d = TournamentDeck.fromJson({'inks': ['Steel', 'Amber']})!;
    expect(d.archetype, 'Amber/Steel');
  });

  test('agrège parts, winrates, cartes clés et matchups', () {
    List<DeckCard> list(String extra) =>
        [DeckCard('Core', 4), DeckCard(extra, 2)];
    final decks = [
      TournamentDeck(archetype: 'A', cards: list('x'), rank: 1, players: 32, wins: 5, losses: 1),
      TournamentDeck(archetype: 'A', cards: list('y'), rank: 12, players: 32, wins: 3, losses: 3),
      TournamentDeck(archetype: 'B', cards: list('z'), rank: 2, players: 32, wins: 4, losses: 2),
    ];
    final meta = buildMeta(
      decks: decks,
      tournaments: const [],
      matches: [MatchResult('A', 'B', 2, 1), MatchResult('B', 'A', 2, 0)],
      format: 'core',
      days: 90,
      now: DateTime.utc(2026, 12, 10),
    );
    final archs = meta['archetypes'] as List;
    final a = archs.first as Map;
    expect(a['name'], 'A');
    expect(a['share'], 66.7);
    expect(a['winrate'], 66.7);
    expect(a['top8'], 1);
    expect((a['coreCards'] as List).map((c) => c['name']), ['Core']);
    expect((a['sampleDecks'] as List).first['rank'], 1);
    final m = meta['matchups'] as Map;
    expect(m['A']['B'], {'wins': 1, 'losses': 1});
    expect(m['B']['A'], {'wins': 1, 'losses': 1});
  });

  test('classe les tournois par importance', () {
    expect(classifyEvent(type: 'DLC', name: 'DLC Nanjing 2026'), EventTier.major);
    expect(classifyEvent(name: 'Disney Lorcana World Championship'), EventTier.major);
    expect(classifyEvent(type: 'CCQ', name: 'Shanghai CCQ 2026 - China Championship Qualifier'),
        EventTier.qualifier);
    expect(classifyEvent(name: 'Set Championship Lyon'), EventTier.qualifier);
    expect(classifyEvent(name: 'Uninkables Masters', players: 70), EventTier.qualifier);
    expect(classifyEvent(name: 'Road To Lorcana 6', players: 10), EventTier.local);
  });

  test('winrate pondéré par importance', () {
    final meta = buildMeta(
      decks: [
        TournamentDeck(archetype: 'A', cards: const [], wins: 6, losses: 0, tier: EventTier.major),
        TournamentDeck(archetype: 'A', cards: const [], wins: 0, losses: 6, tier: EventTier.local),
      ],
      tournaments: const [
        {'tier': 'major'},
        {'tier': 'local'},
      ],
      format: 'core',
      days: 90,
    );
    final a = (meta['archetypes'] as List).single as Map;
    expect(a['winrate'], 50);
    expect(a['weightedWinrate'], 75);
    expect((a['byTier'] as Map)['major'], {'decks': 1, 'wins': 6, 'losses': 0, 'top8': 0});
    expect(meta['tiers'], {'major': 1, 'qualifier': 0, 'local': 1});
  });
}
