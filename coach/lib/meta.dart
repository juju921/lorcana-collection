import 'json_utils.dart';

/// Une carte d'une decklist.
class DeckCard {
  DeckCard(this.name, this.qty);
  final String name;
  final int qty;

  Map<String, Object> toJson() => {'name': name, 'qty': qty};
}

/// Un deck joué en tournoi, avec son résultat.
class TournamentDeck {
  TournamentDeck({
    required this.archetype,
    required this.cards,
    this.player,
    this.playerId,
    this.tournament,
    this.date,
    this.rank,
    this.players,
    this.wins,
    this.losses,
    this.draws,
    this.inks = const [],
  });

  final String archetype;
  final List<DeckCard> cards;
  final String? player;
  final String? playerId;
  final String? tournament;
  final String? date;
  final int? rank;
  final int? players;
  final int? wins;
  final int? losses;
  final int? draws;
  final List<String> inks;

  bool get top8 => rank != null && rank! <= 8;

  /// Lit un deck d'une réponse Lorcanahunter (decklist ou ligne de
  /// classement), en acceptant plusieurs formes possibles.
  static TournamentDeck? fromJson(Map json,
      {String? tournament, String? date, int? players}) {
    final deck = pick(json, ['deck', 'decklist']) ?? json;
    final cards = <DeckCard>[];
    for (final c in pickList(deck, ['cards', 'mainDeck', 'main', 'list', 'decklist'])) {
      if (c is! Map) continue;
      var name = pickString(c, ['fullName', 'name', 'card.fullName', 'card.name', 'cardName']);
      final version = pickString(c, ['version', 'card.version', 'subtitle']);
      if (name == null) continue;
      if (version != null && !name.contains(' - ')) name = '$name - $version';
      final qty = pickInt(c, ['quantity', 'qty', 'count', 'amount', 'copies']) ?? 1;
      cards.add(DeckCard(name, qty));
    }
    final archetype = pickString(json, [
          'archetype.name', 'archetype', 'deck.archetype.name', 'deck.archetype', 'archetypeName',
        ]) ??
        _inksLabel(_inks(json)) ??
        'Inconnu';
    return TournamentDeck(
      archetype: archetype,
      cards: cards,
      player: pickString(json, ['player.name', 'playerName', 'player', 'name']),
      playerId: pickString(json, ['player.id', 'playerId', 'player_id']),
      tournament: tournament,
      date: date,
      rank: pickInt(json, ['rank', 'standing', 'placement', 'position']),
      players: players,
      wins: pickInt(json, ['wins', 'record.wins', 'matchWins']),
      losses: pickInt(json, ['losses', 'record.losses', 'matchLosses']),
      draws: pickInt(json, ['draws', 'ties', 'record.draws']),
      inks: _inks(json),
    );
  }

  static List<String> _inks(Map json) => [
        for (final i in pickList(json, ['inks', 'colors', 'archetype.inks', 'deck.inks', 'deck.colors']))
          '$i',
      ];

  static String? _inksLabel(List<String> inks) =>
      inks.isEmpty ? null : (inks.toList()..sort()).join('/');
}

/// Résultat d'un match entre deux decks (quand la source le fournit).
class MatchResult {
  MatchResult(this.archetypeA, this.archetypeB, this.winsA, this.winsB);
  final String archetypeA;
  final String archetypeB;

  /// Parties gagnées par chaque joueur (ou 1/0 pour un match).
  final int winsA;
  final int winsB;
}

/// Agrège les decks des tournois récents en méta lisible par le coach.
Map<String, Object?> buildMeta({
  required List<TournamentDeck> decks,
  required List<Map<String, Object?>> tournaments,
  List<MatchResult> matches = const [],
  Map<String, double> officialShares = const {},
  required String format,
  required int days,
  DateTime? now,
  int sampleDecksPerArchetype = 3,
  int maxArchetypes = 20,
}) {
  final byArch = <String, List<TournamentDeck>>{};
  for (final d in decks) {
    byArch.putIfAbsent(d.archetype, () => []).add(d);
  }
  final total = decks.length;

  final archetypes = <Map<String, Object?>>[];
  for (final e in byArch.entries) {
    final list = e.value;
    var wins = 0, losses = 0, draws = 0;
    for (final d in list) {
      wins += d.wins ?? 0;
      losses += d.losses ?? 0;
      draws += d.draws ?? 0;
    }
    final played = wins + losses + draws;
    final withList = list.where((d) => d.cards.isNotEmpty).toList()
      ..sort((a, b) => _score(b).compareTo(_score(a)));
    archetypes.add({
      'name': e.key,
      'inks': list.firstWhere((d) => d.inks.isNotEmpty, orElse: () => list.first).inks,
      'decks': list.length,
      'share': officialShares[e.key] ??
          (total == 0 ? 0 : _round(list.length / total * 100)),
      'wins': wins,
      'losses': losses,
      'draws': draws,
      'winrate': played == 0 ? null : _round(wins / played * 100),
      'top8': list.where((d) => d.top8).length,
      'wins_tournament': list.where((d) => d.rank == 1).length,
      'coreCards': _coreCards(withList),
      'sampleDecks': [
        for (final d in withList.take(sampleDecksPerArchetype))
          {
            'player': d.player,
            'tournament': d.tournament,
            'date': d.date,
            'rank': d.rank,
            'players': d.players,
            'record': d.wins == null ? null : '${d.wins}-${d.losses ?? 0}${(d.draws ?? 0) > 0 ? '-${d.draws}' : ''}',
            'cards': [for (final c in d.cards) c.toJson()],
          },
      ],
    });
  }
  archetypes.sort((a, b) => (b['share'] as num).compareTo(a['share'] as num));

  // Matrice des matchups : victoires / défaites de A contre B.
  final matchups = <String, Map<String, Map<String, int>>>{};
  void add(String a, String b, int w, int l) {
    final cell = matchups.putIfAbsent(a, () => {}).putIfAbsent(b, () => {'wins': 0, 'losses': 0});
    cell['wins'] = cell['wins']! + w;
    cell['losses'] = cell['losses']! + l;
  }

  for (final m in matches) {
    if (m.archetypeA == 'Inconnu' || m.archetypeB == 'Inconnu') continue;
    final aWon = m.winsA > m.winsB ? 1 : 0;
    final bWon = m.winsB > m.winsA ? 1 : 0;
    add(m.archetypeA, m.archetypeB, aWon, bWon);
    if (m.archetypeA != m.archetypeB) add(m.archetypeB, m.archetypeA, bWon, aWon);
  }

  return {
    'updatedAt': (now ?? DateTime.now().toUtc()).toIso8601String(),
    'source': 'Lorcanahunter (lorcanahunter.com)',
    'format': format,
    'days': days,
    'decks': total,
    'tournaments': tournaments,
    'archetypes': archetypes.take(maxArchetypes).toList(),
    'matchups': matchups,
  };
}

/// Classe les listes : meilleure place d'abord, puis tournoi le plus gros.
double _score(TournamentDeck d) {
  final rank = d.rank ?? 999;
  final players = d.players ?? 0;
  return players / rank;
}

/// Cartes jouées par la majorité des listes d'un archétype.
List<Map<String, Object>> _coreCards(List<TournamentDeck> lists) {
  if (lists.isEmpty) return const [];
  final count = <String, int>{};
  final copies = <String, int>{};
  for (final d in lists) {
    for (final c in d.cards) {
      count[c.name] = (count[c.name] ?? 0) + 1;
      copies[c.name] = (copies[c.name] ?? 0) + c.qty;
    }
  }
  final result = [
    for (final e in count.entries)
      if (e.value / lists.length > 0.5)
        {
          'name': e.key,
          'playRate': _round(e.value / lists.length * 100),
          'avgQty': _round(copies[e.key]! / e.value),
        },
  ]..sort((a, b) => (b['playRate'] as num).compareTo(a['playRate'] as num));
  return result.take(30).toList();
}

double _round(double v) => (v * 10).round() / 10;
