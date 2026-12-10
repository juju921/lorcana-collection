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

/// Liste texte au format courant : « 4 Elsa - Snow Queen ».
String exportDeck(Deck deck, Map<String, LorcanaCard> byId) {
  final lines = <String>[];
  for (final e in deck.cards.entries) {
    final card = byId[e.key];
    if (card != null) lines.add('${e.value} ${card.fullName}');
  }
  lines.sort((a, b) => a.substring(a.indexOf(' ')).compareTo(b.substring(b.indexOf(' '))));
  return lines.join('\n');
}

/// Lit une liste texte. Renvoie les cartes trouvées et les lignes inconnues.
(Map<String, int>, List<String>) parseDeckList(
    String text, List<LorcanaCard> allCards) {
  String norm(String s) =>
      s.toLowerCase().replaceAll(RegExp(r'[’‘`]'), "'").replaceAll(RegExp(r'\s+'), ' ').trim();
  // Pour un même nom, on préfère l'impression la plus récente.
  final byName = <String, LorcanaCard>{};
  for (final c in allCards) {
    final k = norm(c.fullName);
    final prev = byName[k];
    if (prev == null ||
        (c.setReleasedAt ?? DateTime(0)).isAfter(prev.setReleasedAt ?? DateTime(0))) {
      byName[k] = c;
    }
  }
  final result = <String, int>{};
  final unknown = <String>[];
  for (final raw in text.split('\n')) {
    final line = raw.trim();
    if (line.isEmpty) continue;
    final m = RegExp(r'^(\d+)\s*x?\s+(.+)$').firstMatch(line);
    final qty = m == null ? 1 : int.parse(m.group(1)!);
    final name = m == null ? line : m.group(2)!;
    final card = byName[norm(name)];
    if (card == null) {
      unknown.add(line);
    } else {
      result[card.id] = (result[card.id] ?? 0) + qty;
    }
  }
  return (result, unknown);
}
