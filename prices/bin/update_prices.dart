// Usage : dart run bin/update_prices.dart <dossier_de_sortie>
//
// 1. Télécharge le catalogue et le fichier de prix publics de Cardmarket.
// 2. Télécharge les cartes depuis l'API Lorcast.
// 3. Écrit <sortie>/latest.json et ajoute le jour à <sortie>/history/<set>.json.
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:lorcana_prices/displays.dart';
import 'package:lorcana_prices/french.dart';
import 'package:lorcana_prices/matcher.dart';

/// Identifiant du jeu Lorcana chez Cardmarket. À vérifier sur
/// https://www.cardmarket.com/fr/Lorcana/Data/Download (variable CM_GAME_ID).
final cmGameId = Platform.environment['CM_GAME_ID'] ?? '19';
const cmBase = 'https://downloads.s3.cardmarket.com/productCatalog';
const lorcastBase = 'https://api.lorcast.com/v0';
const userAgent = 'lorcana-collection-prices/0.1';
const frenchCardsUrl =
    'https://lorcanajson.org/files/current/fr/allCards.json';

Future<dynamic> getJson(String url) async {
  final res = await http.get(
    Uri.parse(url),
    headers: {'User-Agent': userAgent},
  );
  if (res.statusCode != 200) {
    throw HttpException('HTTP ${res.statusCode} sur $url');
  }
  return jsonDecode(utf8.decode(res.bodyBytes));
}

double? num_(Map j, List<String> keys) {
  for (final k in keys) {
    final v = j[k];
    if (v is num && v > 0) return v.toDouble();
  }
  return null;
}

Future<void> main(List<String> args) async {
  final out = Directory(args.isEmpty ? 'out' : args.first);
  final today = DateTime.now().toUtc().toIso8601String().substring(0, 10);

  stdout.writeln('Cardmarket : catalogue et prix (jeu $cmGameId)…');
  final catalog = await getJson(
    '$cmBase/productList/products_singles_$cmGameId.json',
  );
  final guide = await getJson('$cmBase/priceGuide/price_guide_$cmGameId.json');
  final products = [
    for (final p in (catalog['products'] as List))
      CmProduct(
        p['idProduct'] as int,
        p['name'] as String,
        p['idExpansion'] as int?,
      ),
  ];
  final guideById = {
    for (final g in (guide['priceGuides'] as List))
      g['idProduct'] as int: g as Map,
  };

  stdout.writeln('Lorcast : sets et cartes…');
  final sets = (await getJson('$lorcastBase/sets'))['results'] as List;
  final cards = <LcCard>[];
  final allCards = <Map<String, Object?>>[]; // toutes les cartes, pour l'app
  for (final s in sets) {
    await Future.delayed(const Duration(milliseconds: 150)); // politesse
    for (final c
        in await getJson('$lorcastBase/sets/${s['code']}/cards') as List) {
      final version = c['version'] as String?;
      final full = version == null || version.isEmpty
          ? c['name'] as String
          : '${c['name']} - $version';
      final digital = (c['image_uris'] as Map?)?['digital'] as Map?;
      allCards.add({
        'id': c['id'],
        'name': c['name'],
        'version': c['version'],
        'collector_number': c['collector_number'],
        'rarity': c['rarity'],
        'ink': c['ink'],
        'inks': c['inks'],
        'cost': c['cost'],
        'inkwell': c['inkwell'],
        'type': c['type'],
        'classifications': c['classifications'],
        'text': c['text'],
        'strength': c['strength'],
        'willpower': c['willpower'],
        'lore': c['lore'],
        'legalities': c['legalities'],
        'image_uris': {
          'digital': {
            'small': digital?['small'],
            'normal': digital?['normal'],
            'large': digital?['large'],
          },
        },
        'set': {'code': '${s['code']}', 'name': s['name']},
        'set_released_at': s['released_at'],
      });
      cards.add(
        LcCard(
          c['id'] as String,
          full,
          '${s['code']}',
          int.tryParse(
                '${c['collector_number']}'.replaceAll(RegExp(r'\D'), ''),
              ) ??
              0,
        ),
      );
    }
  }

  // Textes en français (LorcanaJSON) : un échec ne bloque pas les prix.
  try {
    final fr = frenchIndex(await getJson(frenchCardsUrl) as Map);
    var found = 0;
    for (final c in allCards) {
      final f = fr[frenchKey(
          '${(c['set'] as Map)['code']}', '${c['collector_number']}')];
      if (f == null) continue;
      found++;
      c['name_fr'] = f.name;
      c['version_fr'] = f.version;
      c['text_fr'] = f.text;
    }
    stdout.writeln('Textes français : $found / ${allCards.length} cartes.');
  } catch (e) {
    stdout.writeln('Textes français non récupérés : $e');
  }

  final matches = matchProducts(products, cards);
  stdout.writeln('${matches.length} / ${cards.length} cartes associées.');

  final prices = <String, Map<String, Object?>>{};
  for (final m in matches.entries) {
    final g = guideById[m.value];
    if (g == null) continue;
    prices[m.key] = {
      'cardmarketId': m.value,
      'trend': num_(g, ['trend']),
      'low': num_(g, ['low']),
      'avg1': num_(g, ['avg1']),
      'avg7': num_(g, ['avg7']),
      'avg30': num_(g, ['avg30']),
      'trendFoil': num_(g, ['trend-foil', 'trendFoil']),
      'lowFoil': num_(g, ['low-foil', 'lowFoil']),
    };
  }

  await Directory('${out.path}/history').create(recursive: true);
  await File('${out.path}/cards.json').writeAsString(
    jsonEncode({
      'updatedAt': DateTime.now().toUtc().toIso8601String(),
      'cards': allCards,
    }),
  );
  await File('${out.path}/latest.json').writeAsString(
    jsonEncode({
      'updatedAt':
          guide['createdAt'] ?? DateTime.now().toUtc().toIso8601String(),
      'currency': 'EUR',
      'source': 'Cardmarket price guide',
      'prices': prices,
    }),
  );

  // Historique : un fichier par set, un point [date, tendance, foil] par jour.
  final cardsBySet = <String, List<LcCard>>{};
  for (final c in cards) {
    cardsBySet.putIfAbsent(c.setCode, () => []).add(c);
  }
  for (final e in cardsBySet.entries) {
    final file = File('${out.path}/history/${e.key}.json');
    final history = file.existsSync()
        ? (jsonDecode(await file.readAsString()) as Map<String, dynamic>)
        : <String, dynamic>{};
    for (final c in e.value) {
      final trend = prices[c.id]?['trend'];
      if (trend == null) continue;
      final points = (history[c.id] as List?) ?? [];
      if (points.isNotEmpty && points.last[0] == today) points.removeLast();
      // [date, tendance, tendance foil]
      points.add([today, trend, prices[c.id]?['trendFoil']]);
      history[c.id] = points;
    }
    await file.writeAsString(jsonEncode(history));
  }
  stdout.writeln('Prix écrits dans ${out.path}.');

  // Images des boîtes de boosters : un échec ne bloque pas les prix.
  try {
    await updateDisplays(sets, out);
  } catch (e) {
    stdout.writeln('Images des displays non mises à jour : $e');
  }
}

/// Télécharge l'image de la boîte de chaque set (une seule fois) dans
/// <sortie>/displays/<code>.jpg et écrit <sortie>/displays.json.
Future<void> updateDisplays(List sets, Directory out) async {
  const tcgcsv = 'https://tcgcsv.com/tcgplayer/71';
  final dir = Directory('${out.path}/displays');
  await dir.create(recursive: true);
  final indexFile = File('${out.path}/displays.json');
  // L'index est refait à chaque passage, à partir des images présentes.
  final index = <String, String>{
    for (final f in dir.listSync().whereType<File>())
      if (f.path.endsWith('.jpg'))
        f.uri.pathSegments.last.replaceAll('.jpg', ''):
            'displays/${f.uri.pathSegments.last}',
  };

  try {
    final groups = [
      for (final g in (await getJson('$tcgcsv/groups'))['results'] as List)
        TcgGroup(
          g['groupId'] as int,
          g['name'] as String,
          g['abbreviation'] as String?,
        ),
    ];
    for (final s in sets) {
      final code = '${s['code']}';
      final file = File('${dir.path}/$code.jpg');
      if (file.existsSync()) continue;
      final group = groupForSet(code, '${s['name']}', groups);
      if (group == null) continue;
      await Future.delayed(const Duration(milliseconds: 150)); // politesse
      final products = [
        for (final p
            in (await getJson('$tcgcsv/${group.groupId}/products'))['results']
                as List)
          TcgProduct(
            p['productId'] as int,
            p['name'] as String,
            p['imageUrl'] as String?,
          ),
      ];
      final product = displayProduct(products);
      if (product == null) continue;
      final res = await http.get(
        Uri.parse(largeImage(product.imageUrl!)),
        headers: {'User-Agent': userAgent},
      );
      if (res.statusCode != 200 || res.bodyBytes.length < 2000) continue;
      await file.writeAsBytes(res.bodyBytes);
      index[code] = 'displays/$code.jpg';
      stdout.writeln('Display du set $code : ${product.name}');
    }
  } catch (e) {
    stdout.writeln('Boîtes TCGplayer non mises à jour : $e');
  }

  // Visuels choisis à la main (prices/set-art/<code>.jpg) : ils passent
  // devant la photo de la boîte.
  final art = Directory('set-art');
  if (art.existsSync()) {
    await Directory('${out.path}/art').create(recursive: true);
    for (final f in art.listSync().whereType<File>()) {
      final name = f.uri.pathSegments.last;
      final m = RegExp(
        r'^([A-Za-z0-9]+)(-bandeau|-logo)?\.(jpe?g|png|webp)$',
      ).firstMatch(name);
      if (m == null) continue;
      await f.copy('${out.path}/art/$name');
      index[m.group(1)!] = 'art/$name';
    }
  }

  // Adresse versionnée par le contenu : une image remplacée change d'adresse,
  // donc les navigateurs ne gardent pas l'ancienne en cache.
  for (final e in index.entries.toList()) {
    final file = File('${out.path}/${e.value}');
    if (file.existsSync()) {
      index[e.key] = '${e.value}?v=${contentHash(file.readAsBytesSync())}';
    }
  }

  await indexFile.writeAsString(
    jsonEncode({
      'updatedAt': DateTime.now().toUtc().toIso8601String(),
      'displays': index,
    }),
  );
}
