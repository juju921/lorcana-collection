import 'lorcana_card.dart';

enum DeckFormat { core, infinity }

extension DeckFormatInfo on DeckFormat {
  String get label => switch (this) {
        DeckFormat.core => 'Core Constructed',
        DeckFormat.infinity => 'Infinity Constructed',
      };

  String get description => switch (this) {
        DeckFormat.core =>
          'Format en rotation : cartes de Fabled et des sets suivants, '
              'plus leurs réimpressions.',
        DeckFormat.infinity =>
          'Presque toutes les cartes depuis le premier set, hors liste de bannissement.',
      };
}

/// Premier set légal en Core Constructed depuis la rotation d'août 2026.
const coreFirstSet = 9;

/// Règles de construction : 60 cartes minimum, 4 exemplaires maximum par
/// nom complet, 2 encres maximum.
const deckMinCards = 60;
const deckMaxCopies = 4;
const deckMaxInks = 2;

class Deck {
  Deck({
    required this.id,
    required this.name,
    this.format = DeckFormat.core,
    Map<String, int>? cards,
    DateTime? updatedAt,
  })  : cards = cards ?? {},
        updatedAt = updatedAt ?? DateTime.now().toUtc();

  final String id;
  String name;
  DeckFormat format;

  /// id de carte Lorcast -> nombre d'exemplaires.
  final Map<String, int> cards;
  DateTime updatedAt;

  int get size => cards.values.fold(0, (a, b) => a + b);

  void touch() => updatedAt = DateTime.now().toUtc();

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'format': format.name,
        'cards': cards,
        'updatedAt': updatedAt.toIso8601String(),
      };

  factory Deck.fromJson(Map<String, dynamic> j) => Deck(
        id: j['id'] as String,
        name: j['name'] as String? ?? 'Deck',
        format: DeckFormat.values.firstWhere((f) => f.name == j['format'],
            orElse: () => DeckFormat.core),
        cards: ((j['cards'] as Map?) ?? const {})
            .map((k, v) => MapEntry('$k', (v as num).toInt())),
        updatedAt: DateTime.tryParse('${j['updatedAt']}'),
      );
}

enum Legality { legal, notLegal, banned }

extension LegalityLabel on Legality {
  String get label => switch (this) {
        Legality.legal => 'Légale',
        Legality.notLegal => 'Non légale',
        Legality.banned => 'Bannie',
      };
}

/// Légalité d'une carte dans un format. On se fie d'abord à Lorcast, puis à la
/// règle de rotation (set >= Fabled, ou réimpression d'une carte de ces sets).
class FormatRules {
  FormatRules(List<LorcanaCard> allCards)
      : _coreNames = {
          for (final c in allCards)
            if (_isCoreSet(c.setCode)) c.fullName,
        };

  final Set<String> _coreNames;

  static bool _isCoreSet(String code) {
    final n = int.tryParse(code);
    return n != null && n >= coreFirstSet;
  }

  bool isLegal(LorcanaCard card, DeckFormat format) =>
      status(card, format) == Legality.legal;

  /// Statut de la carte dans le format : celui de Lorcast s'il existe, sinon
  /// la règle de rotation (Core) ; en Infinity, tout est permis sauf les
  /// cartes bannies.
  Legality status(LorcanaCard card, DeckFormat format) {
    final official = card.legalities[format.name];
    if (official != null) {
      return switch (official) {
        'legal' => Legality.legal,
        'banned' => Legality.banned,
        _ => Legality.notLegal,
      };
    }
    return switch (format) {
      DeckFormat.core =>
        _coreNames.contains(card.fullName) ? Legality.legal : Legality.notLegal,
      DeckFormat.infinity => Legality.legal,
    };
  }
}

/// Résultat de la vérification d'un deck.
class DeckCheck {
  DeckCheck({
    required this.size,
    required this.inks,
    required this.overLimit,
    required this.illegal,
  });

  final int size;
  final Set<String> inks;

  /// Noms complets présents en plus de 4 exemplaires.
  final Map<String, int> overLimit;

  /// Cartes non autorisées dans le format.
  final List<LorcanaCard> illegal;

  bool get enoughCards => size >= deckMinCards;
  bool get inksOk => inks.length <= deckMaxInks;
  bool get valid =>
      enoughCards && inksOk && overLimit.isEmpty && illegal.isEmpty;

  List<String> get problems => [
        if (!enoughCards) '${deckMinCards - size} carte(s) manquante(s) pour atteindre $deckMinCards',
        if (!inksOk) '${inks.length} encres utilisées (maximum $deckMaxInks)',
        for (final e in overLimit.entries)
          '${e.key} : ${e.value} exemplaires (maximum $deckMaxCopies)',
        if (illegal.isNotEmpty)
          '${illegal.length} carte(s) non autorisée(s) dans ce format',
      ];

  static DeckCheck of(Deck deck, Map<String, LorcanaCard> byId, FormatRules rules) {
    var size = 0;
    final inks = <String>{};
    final copies = <String, int>{};
    final illegal = <LorcanaCard>[];
    for (final e in deck.cards.entries) {
      size += e.value;
      final card = byId[e.key];
      if (card == null) continue;
      inks.addAll(card.allInks);
      copies[card.fullName] = (copies[card.fullName] ?? 0) + e.value;
      if (!rules.isLegal(card, deck.format)) illegal.add(card);
    }
    return DeckCheck(
      size: size,
      inks: inks,
      overLimit: {
        for (final e in copies.entries)
          if (e.value > deckMaxCopies) e.key: e.value,
      },
      illegal: illegal,
    );
  }
}

/// Simulateur en ligne de Lorcana, avec import et export de decks en texte.
const duelsInkUrl = 'https://duels.ink/';

/// Liste texte au format courant : « 4 Elsa - Snow Queen ».
///
/// C'est aussi le format qu'attend l'import de deck de duels.ink (noms
/// anglais, une carte par ligne, quantité en tête).
String exportDeck(Deck deck, Map<String, LorcanaCard> byId) {
  final byName = <String, int>{};
  for (final e in deck.cards.entries) {
    final card = byId[e.key];
    // Deux impressions d'une même carte ne font qu'une ligne.
    if (card != null) byName[card.fullName] = (byName[card.fullName] ?? 0) + e.value;
  }
  final names = byName.keys.toList()..sort();
  return [for (final n in names) '${byName[n]} $n'].join('\n');
}

String _normName(String s) => s
    .toLowerCase()
    .replaceAll(RegExp(r'[’‘`´]'), "'")
    .replaceAll(RegExp(r'[“”]'), '"')
    // Tirets longs et tirets collés : « Elsa–Snow Queen » = « Elsa - Snow Queen ».
    .replaceAll(RegExp(r'\s*[-–—]\s+|\s+[-–—]\s*'), ' - ')
    .replaceAll(RegExp(r'\s+'), ' ')
    .trim();

/// En-têtes de section qu'on trouve dans les exports (duels.ink, Dreamborn,
/// Inkdecks…) : « Characters (20) », « // Actions », « # Deck », « Total: 60 ».
final _sectionLine = RegExp(
    r'^(//|#|---|deck\s*:|total\b|characters?\b|actions?\b|songs?\b|items?\b|'
    r'locations?\b|personnages?\b|objets?\b|chansons?\b|lieux?\b)',
    caseSensitive: false);

/// Lit une liste texte. Renvoie les cartes trouvées et les lignes inconnues.
///
/// Accepte « 4 Nom - Version », « 4x Nom », « Nom x4 », les noms français,
/// les tirets longs et les en-têtes de section des exports duels.ink.
(Map<String, int>, List<String>) parseDeckList(
    String text, List<LorcanaCard> allCards) {
  // Pour un même nom, on préfère l'impression la plus récente.
  final byName = <String, LorcanaCard>{};
  void index(String? name, LorcanaCard c) {
    if (name == null || name.isEmpty) return;
    final k = _normName(name);
    final prev = byName[k];
    if (prev == null ||
        (c.setReleasedAt ?? DateTime(0)).isAfter(prev.setReleasedAt ?? DateTime(0))) {
      byName[k] = c;
    }
  }
  for (final c in allCards) {
    index(c.fullName, c);
  }
  // Les noms français ne remplacent jamais un nom anglais identique.
  for (final c in allCards) {
    final fr = c.fullNameFr;
    if (fr != null && !byName.containsKey(_normName(fr))) index(fr, c);
  }

  // Numéro « set-carte », ex. « (14-40) » dans les exports duels.ink en français.
  String printKey(String set, String number) =>
      '${set.toLowerCase().replaceFirst(RegExp(r'^0+(?=.)'), '')}-'
      '${number.toLowerCase().replaceFirst(RegExp(r'^0+(?=.)'), '')}';
  final byPrint = {for (final c in allCards) printKey(c.setCode, c.collectorNumber): c};
  final printSuffix = RegExp(r'[(\[]\s*([a-z0-9]+)\s*[-/]\s*([a-z0-9]+)\s*[)\]]\s*$',
      caseSensitive: false);

  LorcanaCard? find(String name) {
    final print = printSuffix.firstMatch(name);
    if (print != null) {
      final card = byPrint[printKey(print.group(1)!, print.group(2)!)];
      if (card != null) return card;
    }
    final card = byName[_normName(name)];
    if (card != null) return card;
    // « Elsa - Snow Queen (1-42) » ou « Elsa - Snow Queen [TFC] » : on enlève le suffixe.
    final trimmed = name.replaceAll(RegExp(r'\s*[(\[][^)\]]*[)\]]\s*$'), '');
    return trimmed == name ? null : byName[_normName(trimmed)];
  }

  final result = <String, int>{};
  final unknown = <String>[];
  for (final raw in text.split('\n')) {
    final line = raw.replaceAll('\t', ' ').trim();
    if (line.isEmpty) continue;
    final lead = RegExp(r'^(\d+)\s*[x×]?\s+(.+)$', caseSensitive: false).firstMatch(line);
    final tail = RegExp(r'^(.+?)\s+[x×]\s*(\d+)$', caseSensitive: false).firstMatch(line);
    final (qty, name) = lead != null
        ? (int.parse(lead.group(1)!), lead.group(2)!)
        : tail != null
            ? (int.parse(tail.group(2)!), tail.group(1)!)
            : (1, line);
    final card = find(name);
    if (card != null) {
      result[card.id] = (result[card.id] ?? 0) + qty;
    } else if (lead == null && tail == null && _sectionLine.hasMatch(line)) {
      continue; // en-tête de section, pas une carte
    } else {
      unknown.add(line);
    }
  }
  return (result, unknown);
}
