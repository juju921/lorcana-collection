// Usage : dart run bin/update_meta.dart <dossier_de_sortie>
//
// Récupère les tournois des derniers jours sur Lorcanahunter (classements et
// decklists publiques), calcule le méta par archétype et écrit
// <sortie>/coach/meta.json, que lit la fonction Supabase « coach ».
//
// Variables : LORCANAHUNTER_CLIENT_ID, LORCANAHUNTER_CLIENT_SECRET,
// COACH_DAYS (90 par défaut), COACH_FORMAT (core par défaut).
import 'dart:convert';
import 'dart:io';

import 'package:lorcana_coach/json_utils.dart';
import 'package:lorcana_coach/lorcanahunter.dart';
import 'package:lorcana_coach/meta.dart';

Future<void> main(List<String> args) async {
  final env = Platform.environment;
  final id = env['LORCANAHUNTER_CLIENT_ID'] ?? '';
  final secret = env['LORCANAHUNTER_CLIENT_SECRET'] ?? '';
  if (id.isEmpty || secret.isEmpty) {
    stderr.writeln('LORCANAHUNTER_CLIENT_ID / LORCANAHUNTER_CLIENT_SECRET absents.');
    exit(2);
  }
  final days = int.tryParse(env['COACH_DAYS'] ?? '') ?? 90;
  final format = env['COACH_FORMAT'] ?? 'core';
  final out = Directory('${args.isEmpty ? 'out' : args.first}/coach')..createSync(recursive: true);
  final since = DateTime.now().toUtc().subtract(Duration(days: days)).toIso8601String().substring(0, 10);

  final api = LorcanaHunter(id, secret);
  await api.authenticate();

  // Parts de méta officielles de Lorcanahunter (fenêtre max : 90 jours).
  final shares = <String, double>{};
  final archJson = await api.get('/archetypes', {'days': '${days.clamp(15, 90)}', 'format': format});
  for (final a in items(archJson)) {
    final name = pickString(a, ['name', 'archetype', 'archetype.name']);
    final share = pick(a, ['share', 'metaShare', 'percentage', 'percent']);
    if (name != null && share is num) shares[name] = share.toDouble();
  }
  stdout.writeln('Archétypes Lorcanahunter : ${shares.length}');

  // Tournois récents (pagination).
  final tournaments = <Map>[];
  for (var page = 1; page <= 20; page++) {
    final json = await api.get('/tournaments', {
      'format': format,
      'dateFrom': since,
      'page': '$page',
      'limit': '100',
    });
    final list = items(json).whereType<Map>().toList();
    tournaments.addAll(list);
    if (page == 1 && list.isNotEmpty) stdout.writeln('Champs d\'un tournoi : ${list.first.keys.join(', ')}');
    if (list.length < 100) break;
  }
  stdout.writeln('Tournois depuis le $since : ${tournaments.length}');

  final decks = <TournamentDeck>[];
  final matches = <MatchResult>[];
  final summary = <Map<String, Object?>>[];
  for (final t in tournaments) {
    final tid = pickString(t, ['id', 'tournamentId', 'slug']);
    if (tid == null) continue;
    final name = pickString(t, ['name', 'title']) ?? 'Tournoi';
    final date = pickString(t, ['date', 'startDate', 'startsAt', 'start_date'])?.substring(0, 10);
    final detail = await api.get('/tournaments/$tid');
    final standings = pickList(detail, ['standings', 'tournament.standings', 'results', 'players']);
    final players = pickInt(detail, ['players', 'playerCount', 'participants', 'tournament.playerCount']) ??
        pickInt(t, ['players', 'playerCount', 'participants']) ??
        (standings.isEmpty ? null : standings.length);

    final tier = classifyEvent(
      type: pickString(t, ['eventType', 'type', 'category']) ?? pickString(detail, ['eventType', 'type']),
      name: name,
      players: players,
    );
    final lists = await api.get('/tournaments/$tid/decklists');
    final tDecks = <TournamentDeck>[];
    for (final d in items(lists).whereType<Map>()) {
      final deck = TournamentDeck.fromJson(d, tournament: name, date: date, players: players, tier: tier);
      if (deck != null) tDecks.add(deck);
    }
    // Ligne de classement sans liste publique : on garde l'archétype et le score.
    final seenRanks = {for (final d in tDecks) d.rank};
    for (final s in standings.whereType<Map>()) {
      final deck = TournamentDeck.fromJson(s, tournament: name, date: date, players: players, tier: tier);
      if (deck == null || seenRanks.contains(deck.rank)) continue;
      if (deck.archetype != 'Inconnu') tDecks.add(deck);
    }
    decks.addAll(tDecks);
    matches.addAll(_matches(detail, tDecks));
    summary.add({
      'name': name,
      'date': date,
      'players': players,
      'tier': tier.name,
      'country': pickString(t, ['country', 'countryCode']),
    });
    stdout.writeln('  $date [${tier.name}] $name : ${tDecks.length} decks');
  }

  final meta = buildMeta(
    decks: decks,
    tournaments: summary,
    matches: matches,
    officialShares: shares,
    format: format,
    days: days,
  );
  stdout.writeln('Decks : ${decks.length}, matchs croisés : ${matches.length}');
  await File('${out.path}/meta.json').writeAsString(jsonEncode(meta));
}

/// Matchs ronde par ronde, si le détail du tournoi les contient. On relie
/// chaque joueur à l'archétype de sa liste.
List<MatchResult> _matches(Object? detail, List<TournamentDeck> decks) {
  final byPlayer = <String, String>{
    for (final d in decks) ...{
      if (d.playerId != null) d.playerId!: d.archetype,
      if (d.player != null) d.player!: d.archetype,
    },
  };
  final result = <MatchResult>[];
  var rounds = pickList(detail, ['rounds', 'tournament.rounds']);
  if (rounds.isEmpty) {
    final flat = pickList(detail, ['matches', 'pairings', 'tournament.matches']);
    if (flat.isNotEmpty) rounds = [{'matches': flat}];
  }
  for (final r in rounds) {
    for (final m in pickList(r, ['matches', 'pairings', 'games'])) {
      if (m is! Map) continue;
      String? who(List<String> keys) => pickString(m, keys);
      final a = who(['player1.id', 'player1Id', 'playerA.id', 'player1.name', 'player1', 'playerA']);
      final b = who(['player2.id', 'player2Id', 'playerB.id', 'player2.name', 'player2', 'playerB']);
      final archA = byPlayer[a], archB = byPlayer[b];
      if (archA == null || archB == null) continue;
      var winsA = pickInt(m, ['player1Wins', 'player1.wins', 'scoreA', 'wins1']);
      var winsB = pickInt(m, ['player2Wins', 'player2.wins', 'scoreB', 'wins2']);
      if (winsA == null || winsB == null) {
        final winner = who(['winner.id', 'winnerId', 'winner.name', 'winner']);
        if (winner == null) continue;
        winsA = winner == a ? 1 : 0;
        winsB = winner == b ? 1 : 0;
      }
      result.add(MatchResult(archA, archB, winsA, winsB));
    }
  }
  return result;
}
