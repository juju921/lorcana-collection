/// Coach hors ligne : analyse d'un deck avec des règles simples, calculées
/// sur l'appareil (aucune connexion, aucune IA distante).
library;

import 'dart:math';

import 'deck.dart';
import 'lorcana_card.dart';

// ---------------------------------------------------------------------------
// Lecture des cartes
// ---------------------------------------------------------------------------

/// Mots-clés lus dans le texte anglais de la carte (Lorcast).
const coachKeywords = [
  'Evasive',
  'Bodyguard',
  'Ward',
  'Rush',
  'Shift',
  'Singer',
  'Challenger',
  'Resist',
  'Support',
  'Reckless',
];

const keywordLabels = {
  'Evasive': 'Insaisissable',
  'Bodyguard': 'Garde du corps',
  'Ward': 'Protection',
  'Rush': 'Hâte',
  'Shift': 'Alter',
  'Singer': 'Chanteur',
  'Challenger': 'Offensif',
  'Resist': 'Résistance',
  'Support': 'Soutien',
  'Reckless': 'Imprudent',
};

final _drawRe = RegExp(r'\bdraws? (a|an|\d+|one|two|three|four) cards?\b|\bdraw cards?\b',
    caseSensitive: false);
final _removalRe = RegExp(
    r'\bbanish (chosen|all|each|another|up to)\b|\bdeal \d+ damage\b|'
    r'\breturn (chosen|another chosen|up to \d+ chosen|all) (opposing )?(characters?|items?|locations?)'
    r"[^.]*\bto (their|its) (player's|owner's) hands?\b|\bmove \d+ damage\b",
    caseSensitive: false);

extension CoachCard on LorcanaCard {
  bool get isCharacter => types.contains('Character');
  bool get isSong =>
      types.contains('Song') || (text?.toLowerCase().contains('sing this song') ?? false);
  bool get isAction => types.contains('Action') && !isSong;
  bool get isItem => types.contains('Item');
  bool get isLocation => types.contains('Location');

  bool hasKeyword(String keyword) =>
      text != null && RegExp('\\b$keyword\\b').hasMatch(text!);

  /// La carte fait piocher.
  bool get draws => text != null && _drawRe.hasMatch(text!);

  /// La carte peut retirer une menace adverse (bannir, dégâts, renvoi en main).
  bool get removes => text != null && _removalRe.hasMatch(text!);

  /// Valeur « Singer N » si la carte l'a.
  int? get singerValue {
    final m = RegExp(r'\bSinger (\d+)').firstMatch(text ?? '');
    return m == null ? null : int.parse(m.group(1)!);
  }
}

// ---------------------------------------------------------------------------
// Statistiques
// ---------------------------------------------------------------------------

/// Chiffres d'une liste de cartes (deck du joueur ou liste type d'un archétype).
class DeckStats {
  DeckStats._(this.entries);

  /// (carte, exemplaires) ; les exemplaires peuvent être des moyennes.
  final List<(LorcanaCard, num)> entries;

  factory DeckStats.of(Deck deck, Map<String, LorcanaCard> byId) => DeckStats._([
        for (final e in deck.cards.entries)
          if (byId[e.key] case final c?) (c, e.value),
      ]);

  factory DeckStats.fromEntries(List<(LorcanaCard, num)> entries) => DeckStats._(entries);

  num _sum(bool Function(LorcanaCard) test) =>
      entries.fold<num>(0, (a, e) => test(e.$1) ? a + e.$2 : a);

  num get size => entries.fold<num>(0, (a, e) => a + e.$2);
  num get inkable => _sum((c) => c.inkwell);
  double get inkableRatio => size == 0 ? 0 : inkable / size;
  num get characters => _sum((c) => c.isCharacter);
  num get actions => _sum((c) => c.isAction);
  num get songs => _sum((c) => c.isSong);
  num get items => _sum((c) => c.isItem);
  num get locations => _sum((c) => c.isLocation);
  num get draw => _sum((c) => c.draws);
  num get removal => _sum((c) => c.removes);
  num keyword(String k) => _sum((c) => c.hasKeyword(k));

  /// Cartes jouables aux tours 1 et 2.
  num get early => _sum((c) => (c.cost ?? 0) <= 2);
  num get expensive => _sum((c) => (c.cost ?? 0) >= 7);

  double get averageCost {
    if (size == 0) return 0;
    final total = entries.fold<num>(0, (a, e) => a + (e.$1.cost ?? 0) * e.$2);
    return total / size;
  }

  /// Lore moyen d'un personnage du deck.
  double get averageLore {
    final n = characters;
    if (n == 0) return 0;
    return _loreTotal / n;
  }

  num get _loreTotal =>
      entries.fold<num>(0, (a, e) => e.$1.isCharacter ? a + (e.$1.lore ?? 0) * e.$2 : a);

  /// Nombre d'exemplaires par coût (0 à 7+).
  List<num> get curve {
    final out = List<num>.filled(8, 0);
    for (final (c, q) in entries) {
      out[min(c.cost ?? 0, 7)] += q;
    }
    return out;
  }

  /// Cartes jouées à 1 ou 2 exemplaires.
  int get singletons => _byName.values.where((q) => q > 0 && q <= 2).length;

  Map<String, num> get _byName {
    final m = <String, num>{};
    for (final (c, q) in entries) {
      m[c.fullName] = (m[c.fullName] ?? 0) + q;
    }
    return m;
  }

  Set<String> get inks => {for (final (c, _) in entries) ...c.allInks};
}

// ---------------------------------------------------------------------------
// Probabilités
// ---------------------------------------------------------------------------

double _logChoose(int n, int k) {
  if (k < 0 || k > n) return double.negativeInfinity;
  var r = 0.0;
  for (var i = 1; i <= k; i++) {
    r += log(n - k + i) - log(i);
  }
  return r;
}

/// Chance de voir au moins une des [hits] cartes en en piochant [draws]
/// dans un paquet de [deck] cartes (loi hypergéométrique).
double chanceAtLeastOne(int deck, int hits, int draws) {
  if (hits <= 0 || deck <= 0) return 0;
  if (hits >= deck) return 1;
  final miss = _logChoose(deck - hits, draws) - _logChoose(deck, draws);
  return miss == double.negativeInfinity ? 1 : 1 - exp(miss);
}

/// Même chance, avec un mulligan complet si la première main n'a rien (approché).
double chanceWithMulligan(int deck, int hits, int draws) {
  final p = chanceAtLeastOne(deck, hits, draws);
  return 1 - (1 - p) * (1 - p);
}

// ---------------------------------------------------------------------------
// Conseils
// ---------------------------------------------------------------------------

enum AdviceLevel { blocking, warning, tip, strength }

extension AdviceLevelLabel on AdviceLevel {
  String get label => switch (this) {
        AdviceLevel.blocking => 'À corriger',
        AdviceLevel.warning => 'À surveiller',
        AdviceLevel.tip => 'Idée',
        AdviceLevel.strength => 'Point fort',
      };
}

class Advice {
  const Advice(this.level, this.title, this.detail);
  final AdviceLevel level;
  final String title;
  final String detail;
}

/// Objectif chiffré de construction, avec la valeur actuelle du deck.
class BuildTarget {
  const BuildTarget(this.label, this.value, this.min, this.max, this.why);
  final String label;
  final num value;
  final num min;
  final num? max;
  final String why;

  bool get ok => value >= min && (max == null || value <= max!);
  String get range => max == null ? '$min ou plus' : '$min à $max';
}

enum DeckStyle { aggro, midrange, control }

extension DeckStyleInfo on DeckStyle {
  String get label => switch (this) {
        DeckStyle.aggro => 'Agressif (aggro)',
        DeckStyle.midrange => 'Milieu de courbe (midrange)',
        DeckStyle.control => 'Contrôle',
      };

  String get plan => switch (this) {
        DeckStyle.aggro =>
          'Pose des personnages pas chers dès les premiers tours et quête le plus vite possible. '
              "Ton but est d'atteindre 20 lore avant que l'adversaire ne se stabilise.",
        DeckStyle.midrange =>
          'Prends le contrôle du plateau avec des personnages efficaces, défie quand '
              "l'échange t'est favorable, et quête dès que tu es en sécurité.",
        DeckStyle.control =>
          "Survis au début de partie, retire les menaces de l'adversaire et prends l'avantage "
              'en cartes, puis gagne avec tes grosses cartes en fin de partie.',
      };
}

/// Rapport complet du coach hors ligne sur un deck.
class DeckReport {
  DeckReport({
    required this.stats,
    required this.style,
    required this.score,
    required this.advice,
    required this.targets,
    required this.keepCards,
  });

  final DeckStats stats;
  final DeckStyle style;

  /// Note sur 100 (indicative).
  final int score;
  final List<Advice> advice;
  final List<BuildTarget> targets;

  /// Cartes à chercher dans la main de départ.
  final List<LorcanaCard> keepCards;

  List<Advice> get strengths => [for (final a in advice) if (a.level == AdviceLevel.strength) a];
  List<Advice> get weaknesses => [
        for (final a in advice)
          if (a.level == AdviceLevel.blocking || a.level == AdviceLevel.warning) a,
      ];
  List<Advice> get tips => [for (final a in advice) if (a.level == AdviceLevel.tip) a];

  /// Le conseil le plus important (pour un résumé d'une ligne).
  Advice? get top => advice.firstOrNull;
}

DeckStyle guessStyle(DeckStats s) {
  if (s.size == 0) return DeckStyle.midrange;
  final avg = s.averageCost;
  final aggroSignals = s.early / s.size + (s.keyword('Rush') + s.keyword('Evasive')) / s.size / 2;
  if (avg <= 3.0 || (avg <= 3.4 && aggroSignals >= 0.35)) return DeckStyle.aggro;
  if (avg >= 4.0 || s.removal >= 12) return DeckStyle.control;
  return DeckStyle.midrange;
}

/// Objectifs de construction pour un deck de 60 cartes, adaptés au style.
List<BuildTarget> buildTargets(DeckStats s, DeckStyle style) {
  final early = switch (style) {
    DeckStyle.aggro => (16, null),
    DeckStyle.midrange => (12, 22),
    DeckStyle.control => (8, 18),
  };
  return [
    BuildTarget('Cartes', s.size, deckMinCards, deckMinCards,
        '60 cartes exactement : chaque carte en plus éloigne tes meilleures pioches.'),
    BuildTarget('Cartes encrables', s.inkable, 42, null,
        "Il faut pouvoir mettre une carte dans l'encrier chaque tour sans jeter une carte utile."),
    BuildTarget('Coût 1 et 2', s.early, early.$1, early.$2,
        'De quoi jouer dès les tours 1 et 2 pour ne pas prendre de retard.'),
    BuildTarget('Personnages', s.characters, style == DeckStyle.control ? 22 : 28, null,
        'Ce sont eux qui quêtent : sans personnages, pas de lore.'),
    BuildTarget('Coût 7 et plus', s.expensive, 0, style == DeckStyle.control ? 10 : 6,
        'Les grosses cartes restent coincées en main au début de la partie.'),
    BuildTarget('Pioche', s.draw, 4, null,
        'Piocher plus de cartes évite de tomber à court en fin de partie.'),
    BuildTarget('Retrait (bannir, dégâts, renvoi)', s.removal, style == DeckStyle.aggro ? 4 : 8, null,
        "Pour gérer les menaces de l'adversaire, surtout les personnages Insaisissables."),
  ];
}

/// Analyse un deck et renvoie le rapport du coach.
DeckReport analyzeDeck(Deck deck, Map<String, LorcanaCard> byId, FormatRules? rules) {
  final s = DeckStats.of(deck, byId);
  final style = guessStyle(s);
  final targets = buildTargets(s, style);
  final advice = <Advice>[];
  void add(AdviceLevel l, String t, String d) => advice.add(Advice(l, t, d));

  // --- Règles de construction ---
  final check = rules == null ? null : DeckCheck.of(deck, byId, rules);
  if (s.size < deckMinCards) {
    add(AdviceLevel.blocking, 'Il manque ${deckMinCards - s.size} carte(s)',
        'Un deck doit contenir au moins 60 cartes. Complète d\'abord avec des 4 exemplaires de tes meilleures cartes à petit coût.');
  } else if (s.size > deckMinCards) {
    add(AdviceLevel.warning, '${s.size} cartes : vise 60 pile',
        'Plus le deck est gros, moins tu as de chances de piocher tes cartes clés. Retire les cartes les moins utiles.');
  }
  if (s.inks.length > deckMaxInks) {
    add(AdviceLevel.blocking, '${s.inks.length} encres utilisées',
        'Un deck ne peut utiliser que 2 encres au maximum. Garde les deux qui portent ton plan de jeu.');
  }
  for (final e in check?.overLimit.entries ?? const <MapEntry<String, int>>[]) {
    add(AdviceLevel.blocking, '${e.key} : ${e.value} exemplaires',
        'Une même carte (même nom et même version) est limitée à 4 exemplaires.');
  }
  if (check != null && check.illegal.isNotEmpty) {
    add(AdviceLevel.blocking, '${check.illegal.length} carte(s) interdite(s) en ${deck.format.label}',
        'Remplace : ${check.illegal.map((c) => c.fullName).take(4).join(', ')}.');
  }
  if (s.size == 0) {
    return DeckReport(stats: s, style: style, score: 0, advice: advice, targets: targets, keepCards: const []);
  }

  // --- Encre ---
  final inkPct = (s.inkableRatio * 100).round();
  // Ramené à 60 cartes, pour juger aussi un deck pas encore complet.
  final inkable60 = s.inkableRatio * 60;
  if (inkable60 < 36) {
    add(AdviceLevel.warning, 'Seulement $inkPct % de cartes encrables (${s.inkable.round()})',
        "Tu risques de ne pas pouvoir encrer chaque tour. Vise au moins 42 cartes encrables sur 60 (70 %) : remplace des cartes non encrables par des équivalents encrables.");
  } else if (inkable60 < 42) {
    add(AdviceLevel.tip, '${s.inkable} cartes encrables ($inkPct %)',
        'Correct, mais 42 ou plus rend tes mains de départ plus faciles à garder.');
  } else {
    add(AdviceLevel.strength, 'Bonne base d\'encre ($inkPct % encrables)',
        "Tu pourras encrer presque à chaque tour sans sacrifier tes meilleures cartes.");
  }

  // --- Courbe ---
  final avg = s.averageCost;
  final avgTxt = avg.toStringAsFixed(1).replaceAll('.', ',');
  final minEarly = style == DeckStyle.aggro ? 16 : style == DeckStyle.control ? 8 : 12;
  if (s.early < minEarly) {
    add(AdviceLevel.warning, 'Début de partie lent (${s.early} cartes à 1-2)',
        "Tu n'auras souvent rien à jouer aux tours 1 et 2. Ajoute des personnages à 1 ou 2 d'encre, idéalement en 4 exemplaires.");
  } else {
    add(AdviceLevel.strength, 'Bon début de partie (${s.early} cartes à 1-2)',
        'Tu as de quoi jouer dès les premiers tours.');
  }
  final maxExpensive = style == DeckStyle.control ? 10 : 6;
  if (s.expensive > maxExpensive) {
    add(AdviceLevel.warning, 'Beaucoup de cartes chères (${s.expensive} à 7+)',
        'Elles bloquent ta main au début. Garde seulement les plus fortes, et ajoute de la pioche ou des effets qui accélèrent l\'encre.');
  }
  if (avg > 4.2) {
    add(AdviceLevel.warning, 'Coût moyen élevé ($avgTxt)',
        'Ton deck est lent : face à un deck agressif, tu risques de perdre avant de jouer tes grosses cartes.');
  } else if (avg < 2.6) {
    add(AdviceLevel.tip, 'Coût moyen très bas ($avgTxt)',
        'Ton deck va vite, mais peut manquer de cartes en fin de partie : quelques cartes de pioche aident à tenir la distance.');
  }

  // --- Composition ---
  final minChars = style == DeckStyle.control ? 22 : 28;
  if (s.characters < minChars) {
    add(AdviceLevel.warning, 'Peu de personnages (${s.characters})',
        'Seuls les personnages (et les lieux) rapportent du lore. Vise au moins $minChars personnages.');
  }
  if (s.characters > 0 && s.averageLore < 1.4) {
    add(AdviceLevel.tip, 'Peu de lore par personnage (${s.averageLore.toStringAsFixed(1).replaceAll('.', ',')} en moyenne)',
        'Il te faudra beaucoup de tours pour atteindre 20. Ajoute des personnages à 2 ou 3 de lore, ou des lieux.');
  } else if (s.averageLore >= 1.9) {
    add(AdviceLevel.strength, 'Fort potentiel de lore',
        'Tes personnages rapportent beaucoup : chaque quête rapproche vite de la victoire.');
  }
  if (s.draw < 4) {
    add(AdviceLevel.tip, 'Peu de pioche (${s.draw} cartes)',
        'Ajouter quelques cartes qui font piocher évite de manquer de ressources en fin de partie.');
  } else if (s.draw >= 8) {
    add(AdviceLevel.strength, 'Bonne pioche (${s.draw} cartes)', 'Tu auras rarement la main vide.');
  }
  final minRemoval = style == DeckStyle.aggro ? 4 : 8;
  if (s.removal < minRemoval) {
    add(AdviceLevel.warning, 'Peu de réponses aux menaces (${s.removal})',
        "Sans cartes qui bannissent, infligent des dégâts ou renvoient en main, un gros personnage adverse ou un Insaisissable peut gagner seul la partie.");
  } else {
    add(AdviceLevel.strength, 'Des réponses aux menaces (${s.removal} cartes)',
        "Tu peux retirer les personnages clés de l'adversaire.");
  }
  if (s.keyword('Evasive') >= 8) {
    add(AdviceLevel.strength, 'Beaucoup d\'Insaisissables (${s.keyword('Evasive')})',
        "Seuls les personnages Insaisissables peuvent les défier : ils quêtent en sécurité.");
  }
  if (s.keyword('Bodyguard') >= 4) {
    add(AdviceLevel.strength, 'Des Gardes du corps (${s.keyword('Bodyguard')})',
        'Ils protègent tes personnages importants des défis adverses.');
  }

  // --- Chansons et Alter ---
  if (s.songs >= 6) {
    final singers = s.entries.fold<num>(0, (a, e) => e.$1.isCharacter && ((e.$1.cost ?? 0) >= 3 || e.$1.singerValue != null) ? a + e.$2 : a);
    if (singers < 12) {
      add(AdviceLevel.tip, '${s.songs} chansons pour $singers chanteurs',
          "Une chanson se joue gratuitement en épuisant un personnage de coût suffisant (ou Chanteur). Ajoute des personnages capables de chanter.");
    } else {
      add(AdviceLevel.strength, 'Chansons bien soutenues',
          'Tu as assez de personnages pour chanter tes chansons gratuitement.');
    }
  }
  final names = <String, num>{};
  for (final (c, q) in s.entries) {
    if (c.isCharacter && !c.hasKeyword('Shift')) names[c.name] = (names[c.name] ?? 0) + q;
  }
  for (final (c, q) in s.entries) {
    if (c.hasKeyword('Shift') && (names[c.name] ?? 0) < q) {
      add(AdviceLevel.tip, 'Alter sans base : ${c.fullName}',
          "Cette carte se joue moins cher sur un personnage nommé ${c.name}. Tu n'en as que ${names[c.name] ?? 0} : ajoute des versions de base.");
    }
  }

  // --- Régularité ---
  if (s.singletons > 6) {
    add(AdviceLevel.tip, '${s.singletons} cartes à 1 ou 2 exemplaires',
        'Un deck régulier joue ses meilleures cartes en 3 ou 4 exemplaires. Concentre-toi sur moins de cartes différentes.');
  }

  // --- Note ---
  var score = 100;
  for (final a in advice) {
    score -= switch (a.level) {
      AdviceLevel.blocking => 20,
      AdviceLevel.warning => 10,
      AdviceLevel.tip => 3,
      AdviceLevel.strength => 0,
    };
  }
  advice.sort((a, b) => a.level.index.compareTo(b.level.index));

  return DeckReport(
    stats: s,
    style: style,
    score: score.clamp(0, 100),
    advice: advice,
    targets: targets,
    keepCards: mulliganTargets(s),
  );
}

/// Cartes à garder en main de départ : les moins chères et les plus jouées.
List<LorcanaCard> mulliganTargets(DeckStats s) {
  final seen = <String>{};
  final list = [
    for (final (c, q) in s.entries)
      if ((c.cost ?? 0) >= 1 && (c.cost ?? 0) <= 3 && q >= 2) (c, q),
  ]..sort((a, b) {
      final d = (a.$1.cost ?? 0) - (b.$1.cost ?? 0);
      return d != 0 ? d : b.$2.compareTo(a.$2);
    });
  return [
    for (final (c, _) in list)
      if (seen.add(c.fullName)) c,
  ].take(8).toList();
}

// ---------------------------------------------------------------------------
// Main de départ
// ---------------------------------------------------------------------------

class HandVerdict {
  HandVerdict(this.keep, this.reasons, this.putBack);
  final bool keep;
  final List<String> reasons;

  /// Cartes conseillées à remettre sous le deck.
  final List<LorcanaCard> putBack;
}

/// Tire une main de 7 cartes au hasard dans le deck.
List<LorcanaCard> drawOpeningHand(DeckStats s, Random random, [int size = 7]) {
  final pool = <LorcanaCard>[
    for (final (c, q) in s.entries) for (var i = 0; i < q.round(); i++) c,
  ]..shuffle(random);
  return pool.take(size).toList();
}

/// Juge une main de départ : assez d'encre, et de quoi jouer tôt.
HandVerdict judgeHand(List<LorcanaCard> hand, {bool fastOpponent = false}) {
  final inkable = hand.where((c) => c.inkwell).length;
  final plays12 = hand.where((c) => (c.cost ?? 0) <= 2).length;
  final plays3 = hand.where((c) => (c.cost ?? 0) <= 3).length;
  final heavy = hand.where((c) => (c.cost ?? 0) >= 6).toList()
    ..sort((a, b) => (b.cost ?? 0) - (a.cost ?? 0));
  final reasons = <String>[];
  var keep = true;
  if (inkable < 3) {
    keep = false;
    reasons.add('Seulement $inkable carte(s) encrable(s) : tu ne pourras pas encrer chaque tour.');
  } else {
    reasons.add('$inkable cartes encrables : assez pour encrer les premiers tours.');
  }
  if (plays12 == 0) {
    keep = keep && !fastOpponent && plays3 >= 2;
    reasons.add('Rien à jouer aux tours 1 et 2.');
  } else {
    reasons.add('$plays12 carte(s) jouable(s) dès les tours 1-2.');
  }
  if (plays3 < 2) {
    keep = false;
    reasons.add('Moins de 2 cartes jouables avant le tour 4 : main trop lente.');
  }
  if (heavy.length >= 3) {
    keep = false;
    reasons.add('${heavy.length} cartes à 6 ou plus : trop lourd pour le début.');
  }
  // On renvoie d'abord les cartes chères, puis l'excédent non encrable.
  final putBack = <LorcanaCard>[
    ...heavy.skip(heavy.length >= 2 ? 1 : heavy.length),
    if (inkable < 3) ...hand.where((c) => !c.inkwell && (c.cost ?? 0) >= 4 && !heavy.contains(c)),
  ];
  if (!keep && putBack.isEmpty) {
    putBack.addAll(hand.where((c) => (c.cost ?? 0) >= 4));
  }
  return HandVerdict(keep, reasons, putBack);
}
