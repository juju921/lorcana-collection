import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:lorcana_coach/topdeck.dart';
import 'package:lorcana_coach/topdeck_import.dart';
import 'package:test/test.dart';

Map<String, Object?> _tournament({String tid = 't1', int start = 1765000000}) => {
  'TID': tid,
  'tournamentName': 'Set Championship Lyon',
  'game': 'Lorcana',
  'format': 'Core Constructed',
  'startDate': start,
  'swissNum': 3,
  'topCut': 0,
  'eventData': {'city': 'Lyon', 'country': 'FR'},
  'standings': [
    {
      'id': 'u1',
      'wins': 3,
      'losses': 0,
      'draws': 0,
      'archetype': 'Amber Steel',
      'decklist': '4 Elsa - Snow Queen\n4 Mickey Mouse – Brave Little Tailor\n52 Filler',
    },
    {
      'id': 'u2',
      'wins': 1,
      'losses': 1,
      'draws': 1,
      'decklist': null,
      'deckObj': {
        'Mainboard': {
          'Elsa - Snow Queen': {'count': 4},
          'Stitch - Rock Star': 2,
        },
      },
    },
    {'id': 'u3', 'wins': 1, 'losses': 2, 'draws': 0, 'decklist': 'https://dreamborn.ink/decks/abc'},
    {'id': 'u4', 'wins': 0, 'losses': 2, 'draws': 1, 'decklist': null},
  ],
  'rounds': [
    {
      'round': 1,
      'tables': [
        {
          'table': 1,
          'players': [
            {'id': 'u1'},
            {'id': 'u4'},
          ],
          'winner_id': 'u1',
          'status': 'Completed',
        },
        {
          'table': 2,
          'players': [
            {'id': 'u2'},
            {'id': 'u3'},
          ],
          'winner': 'Draw',
          'winner_id': null,
          'status': 'Completed',
        },
      ],
    },
    {
      'round': 2,
      'tables': [
        {
          'table': 1,
          'players': [
            {'id': 'u1'},
            {'id': 'u2'},
          ],
          'winner_id': 'u1',
          'status': 'Completed',
        },
        {
          'table': 2,
          'players': [
            {'id': 'u3'},
            {'id': 'u4'},
          ],
          'winner_id': 'u3',
          'status': 'Completed',
        },
      ],
    },
    {
      'round': 3,
      'tables': [
        {
          'table': 1,
          'players': [
            {'id': 'u1'},
            {'id': 'u3'},
          ],
          'winner_id': 'u1',
          'status': 'Completed',
        },
        {
          'table': 2,
          'players': [
            {'id': 'u2'},
            {'id': 'u4'},
          ],
          'winner_id': 'u2',
          'status': 'Completed',
        },
      ],
    },
  ],
};

void main() {
  final fetched = DateTime.utc(2026, 12, 13);

  test('lit les decklists texte, deckObj et liens', () {
    final text = parseDecklist('4 Elsa - Snow Queen\r\n2x Stitch  -  Rock Star\nCommentaire', null)!;
    expect(text, [(name: 'Elsa - Snow Queen', qty: 4), (name: 'Stitch - Rock Star', qty: 2)]);
    final obj = parseDecklist(null, {
      'Mainboard': {'Elsa - Snow Queen': 4},
      'Sideboard': {'Pua': 1},
    })!;
    expect(obj, [(name: 'Elsa - Snow Queen', qty: 4)]);
    expect(parseDecklist('https://dreamborn.ink/decks/abc', null), isNull);
    expect(parseDecklist(null, null), isNull);
  });

  test('pseudonymes stables, salés, sans nom', () {
    expect(pseudonym('u1', 'sel'), pseudonym('u1', 'sel'));
    expect(pseudonym('u1', 'sel'), isNot(pseudonym('u1', 'autre')));
    expect(pseudonym('u1', 'sel'), startsWith('p_'));
  });

  test('normalise tournoi, classement et matchs avec traçabilité', () {
    final b = ImportBatch();
    importTournaments(b, [_tournament()], format: 'Core Constructed', salt: 's', fetchedAt: fetched);
    expect(b.tournaments, hasLength(1));
    final t = b.tournaments.single;
    expect(t['id'], 'topdeck:t1');
    expect(t['sourceUrl'], 'https://topdeck.gg/event/t1');
    expect(t['players'], 4);
    expect(t['entriesWithList'], 2);
    expect(t['rawSha256'], hasLength(64));

    expect(b.entries, hasLength(4));
    final first = b.entries.first;
    expect(first['rank'], 1);
    expect(first['archetypeLabel'], 'Amber Steel');
    expect(first['cardCount'], 60);
    expect((first['cards'] as List)[1], {'name': 'Mickey Mouse - Brave Little Tailor', 'qty': 4});
    expect(b.entries[2]['decklistUrl'], 'https://dreamborn.ink/decks/abc');
    // Aucun identifiant TopDeck en clair.
    expect(jsonEncode([b.entries, b.matches]), isNot(contains('"u1"')));

    expect(b.matches, hasLength(6));
    final draw = b.matches[1];
    expect(draw['result'], 'draw');
    expect(draw['phase'], 'swiss');
    expect(b.issues.where((i) => i.code == 'record_mismatch'), isEmpty);
    expect(b.issues.map((i) => i.code), containsAll(['no_decklist', 'deck_too_small']));
  });

  test('écarte doublons, dates manquantes ou futures et matchs incohérents', () {
    final b = ImportBatch();
    final bad = _tournament(tid: 't2');
    (bad['rounds'] as List).add({
      'round': 'Top 8',
      'tables': [
        {
          'table': 1,
          'players': [
            {'id': 'u1'},
            {'id': 'zz'},
          ],
          'winner_id': 'u1',
          'status': 'Completed',
        },
        {
          'table': 2,
          'players': [
            {'id': 'u2'},
            {'id': 'u3'},
          ],
          'winner_id': 'u4',
          'status': 'Completed',
        },
        {
          'table': 3,
          'players': [
            {'id': 'u2'},
          ],
          'status': 'Bye',
        },
        {
          'table': 4,
          'players': [
            {'id': 'u2'},
            {'id': 'u3'},
          ],
          'status': 'Active',
        },
      ],
    });
    importTournaments(
      b,
      [
        _tournament(),
        _tournament(),
        {'TID': 'nodate'},
        _tournament(tid: 'futur', start: 1900000000),
        bad,
      ],
      format: 'Core Constructed',
      salt: 's',
      fetchedAt: fetched,
    );
    expect(b.tournaments.map((t) => t['sourceId']), ['t1', 't2']);
    final codes = b.issues.map((i) => i.code).toList();
    expect(
      codes,
      containsAll([
        'duplicate_tournament',
        'missing_date',
        'future_date',
        'match_unknown_player',
        'match_winner',
        'match_not_completed',
      ]),
    );
  });

  test('client : clé dans Authorization, corps de recherche, reprise sur 429', () async {
    var calls = 0;
    late Map body;
    final client = MockClient((req) async {
      calls++;
      expect(req.url.toString(), 'https://topdeck.gg/api/v2/tournaments');
      expect(req.headers['Authorization'], 'cle');
      body = jsonDecode(req.body) as Map;
      if (calls == 1) return http.Response('', 429, headers: {'retry-after': '0'});
      return http.Response.bytes(utf8.encode(jsonEncode([_tournament()])), 200);
    });
    final api = TopDeck('cle', client: client, bulkInterval: Duration.zero);
    final list = await api.tournaments(
      format: 'Core Constructed',
      start: DateTime.utc(2026, 12, 1),
      end: DateTime.utc(2026, 12, 8),
      participantMin: 8,
    );
    expect(calls, 2);
    expect(list.single['TID'], 't1');
    expect(body['game'], 'Lorcana');
    expect(body['rounds'], true);
    expect(body['columns'], isNot(contains('name')));
    expect(body['participantMin'], 8);
  });
}
