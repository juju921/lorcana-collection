// Usage : dart run bin/collect_topdeck.dart <dossier_de_sortie>
//
// Collecte les tournois Lorcana terminés sur TopDeck.gg via leur API
// officielle (jamais par scraping, interdit par leurs conditions), vérifie
// les données et écrit un lot d'import pour le Meta Engine :
//
//   <sortie>/meta-engine/sources/topdeck/<AAAA-MM-JJ>/
//     tournaments.ndjson  un tournoi par ligne
//     entries.ndjson      une ligne de classement (+ decklist) par joueur
//     matches.ndjson      un match par ligne
//     issues.json         problèmes relevés (doublons, manques, incohérences)
//     manifest.json       source, paramètres, comptes et empreintes SHA-256
//
// Variables :
//   TOPDECK_API_KEY       clé gratuite de https://topdeck.gg/developers (obligatoire)
//   TOPDECK_PLAYER_SALT   sel secret des pseudonymes de joueurs (obligatoire)
//   TOPDECK_FORMAT        format TopDeck (« Core Constructed » par défaut)
//   TOPDECK_DAYS          fenêtre en jours (30 par défaut)
//   TOPDECK_MIN_PLAYERS   taille minimale d'un tournoi (8 par défaut)
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:lorcana_coach/topdeck.dart';
import 'package:lorcana_coach/topdeck_import.dart';

Future<void> main(List<String> args) async {
  final env = Platform.environment;
  final key = env['TOPDECK_API_KEY'] ?? '';
  final salt = env['TOPDECK_PLAYER_SALT'] ?? '';
  if (key.isEmpty || salt.isEmpty) {
    stderr.writeln('TOPDECK_API_KEY / TOPDECK_PLAYER_SALT absents.');
    exit(2);
  }
  final format = env['TOPDECK_FORMAT'] ?? 'Core Constructed';
  final days = int.tryParse(env['TOPDECK_DAYS'] ?? '') ?? 30;
  final minPlayers = int.tryParse(env['TOPDECK_MIN_PLAYERS'] ?? '') ?? 8;

  final now = DateTime.now().toUtc();
  final from = now.subtract(Duration(days: days));
  final day = now.toIso8601String().substring(0, 10);
  final out = Directory('${args.isEmpty ? 'out' : args.first}/meta-engine/sources/topdeck/$day')
    ..createSync(recursive: true);

  final api = TopDeck(key);
  final batch = ImportBatch();
  final seen = <String>{};
  final requests = <Map<String, Object?>>[];

  // Fenêtres de 7 jours : réponses de taille raisonnable, et une erreur ne
  // fait perdre qu'une semaine.
  for (var start = from; start.isBefore(now); start = start.add(const Duration(days: 7))) {
    var end = start.add(const Duration(days: 7));
    if (end.isAfter(now)) end = now;
    final raw = await api.tournaments(format: format, start: start, end: end, participantMin: minPlayers);
    final before = batch.tournaments.length;
    importTournaments(batch, raw, format: format, salt: salt, fetchedAt: now, seenTids: seen);
    requests.add({
      'endpoint': 'POST ${TopDeck.base}/v2/tournaments',
      'start': start.toIso8601String(),
      'end': end.toIso8601String(),
      'received': raw.length,
      'imported': batch.tournaments.length - before,
    });
    stdout.writeln(
      '${start.toIso8601String().substring(0, 10)} → ${end.toIso8601String().substring(0, 10)} : '
      '${raw.length} tournois reçus, ${batch.tournaments.length - before} importés',
    );
  }

  Future<Map<String, Object>> write(String name, String content) async {
    final f = File('${out.path}/$name');
    await f.writeAsString(content);
    return {'file': name, 'sha256': sha256.convert(utf8.encode(content)).toString()};
  }

  String ndjson(List<Map> rows) => rows.map(jsonEncode).join('\n') + (rows.isEmpty ? '' : '\n');

  final files = [
    await write('tournaments.ndjson', ndjson(batch.tournaments)),
    await write('entries.ndjson', ndjson(batch.entries)),
    await write('matches.ndjson', ndjson(batch.matches)),
    await write('issues.json', const JsonEncoder.withIndent('  ').convert([for (final i in batch.issues) i.toJson()])),
  ];

  final byCode = <String, int>{};
  for (final i in batch.issues) {
    byCode[i.code] = (byCode[i.code] ?? 0) + 1;
  }
  final manifest = {
    'schema': importSchema,
    'source': topdeckSource,
    'collector': 'coach/bin/collect_topdeck.dart',
    'fetchedAt': now.toIso8601String(),
    'query': {
      'game': TopDeck.game,
      'format': format,
      'from': from.toIso8601String(),
      'to': now.toIso8601String(),
      'participantMin': minPlayers,
    },
    'requests': requests,
    'counts': {
      'tournaments': batch.tournaments.length,
      'entries': batch.entries.length,
      'entriesWithList': batch.entries.where((e) => e['cards'] != null).length,
      'matches': batch.matches.length,
      'distinctPlayers': batch.entries.map((e) => e['player']).toSet().length,
      'errors': batch.issues.where((i) => i.level == 'error').length,
      'warnings': batch.issues.where((i) => i.level == 'warning').length,
    },
    'issuesByCode': byCode,
    'privacy': 'Pas de nom de joueur ; identifiants TopDeck remplacés par un HMAC-SHA256 salé.',
    'files': files,
  };
  await File('${out.path}/manifest.json').writeAsString(const JsonEncoder.withIndent('  ').convert(manifest));
  stdout.writeln(const JsonEncoder.withIndent('  ').convert(manifest['counts']));
}
