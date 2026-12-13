import 'dart:convert';

import 'package:crypto/crypto.dart';

import 'json_utils.dart';

/// Version du format d'import produit ici. À incrémenter à chaque changement
/// incompatible des enregistrements.
const importSchema = 'meta-engine.source-import/1';

const topdeckSource = {
  'id': 'topdeck',
  'name': 'TopDeck.gg',
  'url': 'https://topdeck.gg',
  'api': 'https://topdeck.gg/docs/tournaments-v2',
  'terms': 'https://topdeck.gg/developer-terms',
  'attribution': 'Données de tournois : TopDeck.gg (https://topdeck.gg)',
};

/// Problème relevé à la vérification. `error` : l'enregistrement est écarté ;
/// `warning` : il est gardé mais signalé.
class ImportIssue {
  ImportIssue(this.level, this.code, this.ref, this.message);
  final String level;
  final String code;
  final String ref;
  final String message;

  Map<String, String> toJson() => {'level': level, 'code': code, 'ref': ref, 'message': message};
}

/// Résultat de la normalisation d'un lot de tournois TopDeck.
class ImportBatch {
  final tournaments = <Map<String, Object?>>[];
  final entries = <Map<String, Object?>>[];
  final matches = <Map<String, Object?>>[];
  final issues = <ImportIssue>[];

  void warn(String code, String ref, String message) => issues.add(ImportIssue('warning', code, ref, message));
  void error(String code, String ref, String message) => issues.add(ImportIssue('error', code, ref, message));
}

/// Pseudonyme stable d'un joueur : HMAC-SHA256 de son identifiant TopDeck
/// avec un sel secret. On peut compter les joueurs distincts (contrôles de
/// diversité) sans stocker de nom ni d'identifiant réutilisable ailleurs.
String pseudonym(String topdeckId, String salt) {
  final mac = Hmac(sha256, utf8.encode(salt)).convert(utf8.encode(topdeckId));
  return 'p_${mac.toString().substring(0, 20)}';
}

/// Une carte d'une liste : nom complet (« Elsa - Snow Queen ») et nombre.
typedef ParsedCard = ({String name, int qty});

/// Lit une decklist TopDeck : `deckObj` structuré si présent, sinon le texte
/// « 4 Elsa - Snow Queen » ligne par ligne. Renvoie `null` si la liste n'est
/// qu'un lien (ou absente).
List<ParsedCard>? parseDecklist(Object? decklist, Object? deckObj) {
  final fromObj = _parseDeckObj(deckObj);
  if (fromObj != null && fromObj.isNotEmpty) return fromObj;
  if (decklist is! String) return null;
  final text = decklist.trim();
  if (text.isEmpty || RegExp(r'^https?://\S+$').hasMatch(text)) return null;
  final cards = <String, int>{};
  final line = RegExp(r'^\s*(\d+)\s*x?\s+(.+?)\s*$');
  for (final raw in text.split(RegExp(r'[\r\n]+'))) {
    final m = line.firstMatch(raw);
    if (m == null) continue;
    final name = _cleanName(m.group(2)!);
    if (name.isEmpty) continue;
    cards[name] = (cards[name] ?? 0) + int.parse(m.group(1)!);
  }
  return cards.isEmpty ? null : [for (final e in cards.entries) (name: e.key, qty: e.value)];
}

/// `deckObj` : sections (« Mainboard »…) puis carte → nombre ou
/// `{count|quantity|qty}`. Le schéma n'est pas documenté en détail : lecture
/// tolérante.
List<ParsedCard>? _parseDeckObj(Object? deckObj) {
  if (deckObj is! Map) return null;
  final cards = <String, int>{};
  void addCard(String name, Object? v) {
    final qty = v is num ? v.toInt() : pickInt(v, ['count', 'quantity', 'qty', 'amount']);
    final n = _cleanName(name);
    if (qty == null || qty <= 0 || n.isEmpty) return;
    cards[n] = (cards[n] ?? 0) + qty;
  }

  for (final section in deckObj.entries) {
    final key = '${section.key}'.toLowerCase();
    if (key.contains('side') || key == 'metadata') continue;
    final v = section.value;
    if (v is Map) {
      v.forEach((name, value) => addCard('$name', value));
    } else if (v is List) {
      for (final c in v.whereType<Map>()) {
        final name = pickString(c, ['name', 'fullName', 'card']);
        if (name != null) addCard(name, c);
      }
    }
  }
  return [for (final e in cards.entries) (name: e.key, qty: e.value)];
}

String _cleanName(String s) => s.replaceAll(RegExp(r'\s+'), ' ').replaceAll(' – ', ' - ').trim();

String _sha(Object? json) => sha256.convert(utf8.encode(jsonEncode(json))).toString();

/// Normalise et vérifie un lot de tournois renvoyé par `POST /v2/tournaments`.
///
/// [seenTids] sert à écarter les doublons entre plusieurs lots.
void importTournaments(
  ImportBatch batch,
  List<Map> raw, {
  required String format,
  required String salt,
  required DateTime fetchedAt,
  Set<String>? seenTids,
}) {
  final seen = seenTids ?? <String>{};
  for (final t in raw) {
    final tid = pickString(t, ['TID', 'tid']);
    if (tid == null) {
      batch.error('missing_tid', '?', 'Tournoi sans identifiant, ignoré.');
      continue;
    }
    final ref = 'topdeck:$tid';
    if (!seen.add(tid)) {
      batch.warn('duplicate_tournament', ref, 'Tournoi déjà importé, doublon ignoré.');
      continue;
    }
    final startSec = pickInt(t, ['startDate']);
    if (startSec == null) {
      batch.error('missing_date', ref, 'Tournoi sans date, ignoré.');
      continue;
    }
    final start = DateTime.fromMillisecondsSinceEpoch(startSec * 1000, isUtc: true);
    if (start.isAfter(fetchedAt)) {
      batch.error('future_date', ref, 'Date de début dans le futur, ignoré.');
      continue;
    }

    // Classement : un pseudonyme par identifiant TopDeck.
    final standings = pickList(t, ['standings']).whereType<Map>().toList();
    final playerOf = <String, String>{}; // id TopDeck -> pseudonyme
    final tEntries = <Map<String, Object?>>[];
    for (var i = 0; i < standings.length; i++) {
      final s = standings[i];
      final rank = i + 1; // l'API renvoie le classement dans l'ordre
      final pid = pickString(s, ['id']);
      if (pid == null) {
        batch.warn('missing_player_id', '$ref#$rank', 'Ligne de classement sans identifiant joueur.');
        continue;
      }
      if (playerOf.containsKey(pid)) {
        batch.warn('duplicate_player', '$ref#$rank', 'Joueur présent deux fois au classement, doublon ignoré.');
        continue;
      }
      final player = pseudonym(pid, salt);
      playerOf[pid] = player;
      final decklistRaw = pick(s, ['decklist']);
      final cards = parseDecklist(decklistRaw, pick(s, ['deckObj']));
      final entryRef = '$ref:$player';
      final total = cards?.fold<int>(0, (a, c) => a + c.qty);
      if (cards == null) {
        batch.warn(
          'no_decklist',
          entryRef,
          decklistRaw is String && decklistRaw.startsWith('http')
              ? 'Liste disponible seulement en lien.'
              : 'Pas de liste publique.',
        );
      } else {
        if (total! < 60) batch.warn('deck_too_small', entryRef, 'Liste de $total cartes (60 minimum).');
        for (final c in cards) {
          if (c.qty > 4) batch.warn('too_many_copies', entryRef, '${c.qty} exemplaires de « ${c.name} ».');
        }
      }
      tEntries.add({
        'id': entryRef,
        'tournament': ref,
        'player': player,
        'rank': rank,
        'wins': pickInt(s, ['wins']),
        'losses': pickInt(s, ['losses']),
        'draws': pickInt(s, ['draws']),
        'byes': pickInt(s, ['byes']),
        'winsSwiss': pickInt(s, ['winsSwiss']),
        'lossesSwiss': pickInt(s, ['lossesSwiss']),
        'winsBracket': pickInt(s, ['winsBracket']),
        'lossesBracket': pickInt(s, ['lossesBracket']),
        // Étiquette libre saisie sur TopDeck : à normaliser par le Meta Engine.
        'archetypeLabel': pickString(s, ['archetype']),
        'decklistUrl': decklistRaw is String && decklistRaw.trim().startsWith('http') ? decklistRaw.trim() : null,
        'cards': cards == null
            ? null
            : [
                for (final c in cards) {'name': c.name, 'qty': c.qty},
              ],
        'cardCount': total,
      });
    }

    // Rondes et tables.
    final tMatches = <Map<String, Object?>>[];
    final played = <String, int>{}; // pseudonyme -> matchs joués (hors bye)
    for (final r in pickList(t, ['rounds']).whereType<Map>()) {
      final round = pick(r, ['round']);
      final isBracket = round is! num;
      for (final tb in pickList(r, ['tables']).whereType<Map>()) {
        final table = pick(tb, ['table']);
        final status = pickString(tb, ['status']) ?? 'Unknown';
        final mRef = '$ref:r$round:t$table';
        if (status == 'Bye') continue;
        if (status != 'Completed') {
          batch.warn('match_not_completed', mRef, 'Match au statut « $status », ignoré.');
          continue;
        }
        final ps = pickList(tb, ['players']).whereType<Map>().map((p) => pickString(p, ['id'])).toList();
        if (ps.length != 2 || ps.contains(null)) {
          batch.warn('match_players', mRef, 'Match sans exactement deux joueurs identifiés, ignoré.');
          continue;
        }
        final a = playerOf[ps[0]], b = playerOf[ps[1]];
        if (a == null || b == null) {
          batch.warn('match_unknown_player', mRef, 'Joueur absent du classement, match ignoré.');
          continue;
        }
        final winnerId = pickString(tb, ['winner_id']);
        final winnerName = pickString(tb, ['winner']);
        String? winner;
        if (winnerId == ps[0]) {
          winner = a;
        } else if (winnerId == ps[1]) {
          winner = b;
        } else if (winnerId == null && (winnerName == null || winnerName.toLowerCase() == 'draw')) {
          winner = null; // match nul
        } else {
          batch.warn('match_winner', mRef, 'Vainqueur qui ne joue pas ce match, ignoré.');
          continue;
        }
        played[a] = (played[a] ?? 0) + 1;
        played[b] = (played[b] ?? 0) + 1;
        tMatches.add({
          'id': mRef,
          'tournament': ref,
          'round': round,
          'phase': isBracket ? 'bracket' : 'swiss',
          'table': table,
          'playerA': a,
          'playerB': b,
          'winner': winner,
          'result': winner == null ? 'draw' : (winner == a ? 'A' : 'B'),
          'winnerGames': pickInt(tb, ['winner_games']),
          'loserGames': pickInt(tb, ['loser_games']),
        });
      }
    }

    // Cohérence classement / matchs.
    if (tMatches.isNotEmpty) {
      for (final e in tEntries) {
        final record = (e['wins'] as int? ?? 0) + (e['losses'] as int? ?? 0) + (e['draws'] as int? ?? 0);
        final n = played[e['player']] ?? 0;
        if (record != n && record != n + (e['byes'] as int? ?? 0)) {
          batch.warn(
            'record_mismatch',
            e['id'] as String,
            'Bilan du classement ($record) différent des matchs importés ($n).',
          );
        }
      }
    } else {
      batch.warn('no_matches', ref, 'Aucun match exploitable (rondes absentes).');
    }

    final ev = pick(t, ['eventData']);
    batch.tournaments.add({
      'id': ref,
      'source': 'topdeck',
      'sourceId': tid,
      'sourceUrl': 'https://topdeck.gg/event/$tid',
      'name': pickString(t, ['tournamentName', 'name']),
      'game': pickString(t, ['game']),
      'format': pickString(t, ['format']) ?? format,
      'startDate': start.toIso8601String(),
      'swissRounds': pickInt(t, ['swissNum']),
      'topCut': pickInt(t, ['topCut']),
      'players': standings.length,
      'isLeague': pick(t, ['isLeague']) == true,
      'isTeamEvent': pick(t, ['isTeamEvent']) == true,
      'country': pickString(ev, ['country']),
      'city': pickString(ev, ['city']),
      'entries': tEntries.length,
      'entriesWithList': tEntries.where((e) => e['cards'] != null).length,
      'matches': tMatches.length,
      'fetchedAt': fetchedAt.toIso8601String(),
      // Empreinte de la réponse brute : prouve d'où vient l'enregistrement
      // sans conserver les données personnelles qu'elle contient.
      'rawSha256': _sha(t),
    });
    batch.entries.addAll(tEntries);
    batch.matches.addAll(tMatches);
  }
}
