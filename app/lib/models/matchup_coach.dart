/// Coach hors ligne, partie compétitive : forces et faiblesses face aux autres
/// decks, plan de jeu et mulligan par matchup.
///
/// Les chiffres de tournois viennent uniquement du méta publié (gardé sur
/// l'appareil) : aucune statistique n'est inventée. Chaque résultat indique sa
/// source et sa fiabilité, et sous un seuil de matchs on affiche « données
/// insuffisantes ».
library;

import 'dart:math';

import 'coach.dart';
import 'deck_doctor.dart';
import 'lorcana_card.dart';

// ---------------------------------------------------------------------------
// Fiabilité
// ---------------------------------------------------------------------------

enum Reliability { insufficient, low, medium, good }

extension ReliabilityLabel on Reliability {
  String get label => switch (this) {
        Reliability.insufficient => 'Données insuffisantes',
        Reliability.low => 'Fiabilité faible',
        Reliability.medium => 'Fiabilité moyenne',
        Reliability.good => 'Bonne fiabilité',
      };
}

/// Seuil sous lequel on ne publie pas de taux de victoire.
const minGamesForStats = 20;

Reliability reliabilityOf(int games) => games < minGamesForStats
    ? Reliability.insufficient
    : games < 50
        ? Reliability.low
        : games < 150
            ? Reliability.medium
            : Reliability.good;

/// Intervalle de Wilson à 95 % pour un taux de victoire, en pourcentage.
(double, double) wilsonInterval(int wins, int games) {
  if (games == 0) return (0, 100);
  const z = 1.96;
  final p = wins / games;
  final denom = 1 + z * z / games;
  final center = (p + z * z / (2 * games)) / denom;
  final half = z * sqrt(p * (1 - p) / games + z * z / (4 * games * games)) / denom;
  return (max(0, center - half) * 100, min(1, center + half) * 100);
}

/// Taux de victoire observé, avec son incertitude et un verdict prudent.
class WinrateEvidence {
  WinrateEvidence(this.wins, this.losses);
  final int wins;
  final int losses;

  int get games => wins + losses;
  Reliability get reliability => reliabilityOf(games);
  double get winrate => games == 0 ? 0 : wins / games * 100;
  (double, double) get interval => wilsonInterval(wins, games);

  /// 'favorable', 'defavorable', ou 'indecis' quand l'intervalle contient 50 %.
  String get verdict {
    if (reliability == Reliability.insufficient) return 'indecis';
    final (lo, hi) = interval;
    if (lo > 50) return 'favorable';
    if (hi < 50) return 'defavorable';
    return 'indecis';
  }

  String get summary {
    if (reliability == Reliability.insufficient) {
      return 'Données insuffisantes : $games match(s) observé(s), il en faut au moins $minGamesForStats.';
    }
    final (lo, hi) = interval;
    return '${winrate.round()} % de victoires sur $games matchs '
        '(entre ${lo.round()} et ${hi.round()} % avec 95 % de confiance). ${reliability.label}.';
  }
}

// ---------------------------------------------------------------------------
// Profils d'encre (connaissances générales, embarquées)
// ---------------------------------------------------------------------------

class InkProfile {
  const InkProfile(this.style, this.threats, this.howToPlay);
  final String style;
  final String threats;
  final String howToPlay;
}

const inkProfiles = {
  'Amber': InkProfile(
    'Beaucoup de petits personnages, chansons, soins et effets de groupe.',
    'Un plateau large qui quête vite, des Gardes du corps et des personnages qui se soignent.',
    'Retire en priorité les personnages qui renforcent les autres, et ne le laisse pas installer un plateau large sans réponse.',
  ),
  'Amethyst': InkProfile(
    'Pioche, Insaisissables et manipulation (renvoi en main, déplacement de dégâts).',
    "Des Insaisissables qui quêtent sans pouvoir être défiés, et beaucoup d'avantage en cartes.",
    'Garde des réponses pour les Insaisissables (retrait ou tes propres Insaisissables) et mets de la pression avant que la pioche ne fasse effet.',
  ),
  'Emerald': InkProfile(
    'Tempo : Protection, renvois en main, défausse et personnages fuyants.',
    'Des personnages avec Protection que tes actions ne peuvent pas cibler, et des renvois en main qui font perdre ton encre.',
    'Défie plutôt que de cibler les personnages avec Protection, et privilégie plusieurs petites menaces plutôt qu\'une seule grosse.',
  ),
  'Ruby': InkProfile(
    'Agressif : Hâte, Insaisissables, Imprudents et effets qui bannissent.',
    "Des défis dès le tour où le personnage arrive (Hâte) et des dégâts qui punissent chaque personnage épuisé.",
    "Ne laisse pas tes personnages importants épuisés sans protection, joue des personnages à forte volonté et des Gardes du corps.",
  ),
  'Sapphire': InkProfile(
    "Accélération d'encre, objets, lieux et grosses cartes de fin de partie.",
    "Une encre qui grimpe vite pour jouer très tôt des cartes chères, et des objets qui rapportent sur la durée.",
    "Mets de la pression tôt, avant que son encre ne lui permette de jouer ses grosses cartes. Les lieux peuvent être défiés : retire-les s'ils rapportent trop de lore.",
  ),
  'Steel': InkProfile(
    'Dégâts, Résistance, Gardes du corps, objets et retrait.',
    'Beaucoup de dégâts directs et des personnages robustes, difficiles à bannir en un défi.',
    "Joue des Insaisissables ou des personnages avec Protection, et gagne la course au lore plutôt que la bataille du plateau.",
  ),
};

// ---------------------------------------------------------------------------
// Adversaire
// ---------------------------------------------------------------------------

/// Deck adverse : un archétype du méta publié, ou un simple duo d'encres.
class Opponent {
  Opponent.archetype(Archetype this.archetype)
      : inks = archetype.inks,
        name = archetype.name;
  Opponent.inks(this.inks)
      : archetype = null,
        name = inks.map((i) => _inkFr[i] ?? i).join(' / ');

  final Archetype? archetype;
  final List<String> inks;
  final String name;
}

const _inkFr = {
  'Amber': 'Ambre',
  'Amethyst': 'Améthyste',
  'Emerald': 'Émeraude',
  'Ruby': 'Rubis',
  'Sapphire': 'Saphir',
  'Steel': 'Acier',
};

/// Retrouve les cartes d'une liste par nom complet (« Elsa - Snow Queen »).
Map<String, LorcanaCard> cardsByFullName(Iterable<LorcanaCard> all) {
  final out = <String, LorcanaCard>{};
  for (final c in all) {
    out.putIfAbsent(c.fullName.toLowerCase(), () => c);
  }
  return out;
}

/// Archétype du méta auquel le deck ressemble le plus (cartes communes,
/// pondérées par leur taux de jeu), s'il y en a un assez proche.
(Archetype, double)? closestArchetype(DeckStats mine, CoachMeta? meta) {
  if (meta == null) return null;
  final myNames = {for (final (c, _) in mine.entries) c.fullName.toLowerCase()};
  final myInks = mine.inks;
  (Archetype, double)? best;
  for (final a in meta.archetypes) {
    if (a.coreCards.isEmpty) continue;
    if (a.inks.isNotEmpty && !a.inks.toSet().containsAll(myInks)) continue;
    var total = 0.0, shared = 0.0;
    for (final c in a.coreCards) {
      final w = (c.playRate ?? 100).toDouble();
      total += w;
      if (myNames.contains(c.name.toLowerCase())) shared += w;
    }
    final sim = total == 0 ? 0.0 : shared / total;
    if (best == null || sim > best.$2) best = (a, sim);
  }
  return best != null && best.$2 >= 0.35 ? best : null;
}

// ---------------------------------------------------------------------------
// Plan de matchup
// ---------------------------------------------------------------------------

class Threat {
  Threat(this.card, this.answers);
  final LorcanaCard card;

  /// Cartes du joueur qui peuvent la gérer (défi gagnant ou retrait).
  final List<LorcanaCard> answers;
}

class MatchupPlan {
  MatchupPlan({
    required this.opponent,
    required this.evidence,
    required this.basis,
    required this.strengths,
    required this.weaknesses,
    required this.plan,
    required this.keep,
    required this.toss,
    required this.mulliganNotes,
    required this.threats,
    required this.opponentFaster,
  });

  final Opponent opponent;

  /// Résultats de tournois de ton archétype contre celui-ci (null : pas de données).
  final WinrateEvidence? evidence;

  /// Sur quoi repose l'analyse.
  final List<String> basis;
  final List<String> strengths;
  final List<String> weaknesses;
  final List<String> plan;
  final List<LorcanaCard> keep;
  final List<LorcanaCard> toss;
  final String mulliganNotes;
  final List<Threat> threats;
  final bool opponentFaster;
}

MatchupPlan planMatchup({
  required DeckReport mine,
  required Opponent opponent,
  required Map<String, LorcanaCard> byFullName,
  CoachMeta? meta,
  Archetype? myArchetype,
}) {
  final my = mine.stats;
  final basis = <String>['La liste de ton deck (${my.size} cartes), analysée sur ton appareil.'];
  final strengths = <String>[];
  final weaknesses = <String>[];
  final plan = <String>[];

  // --- Profil de l'adversaire ---
  DeckStats? opp;
  final a = opponent.archetype;
  if (a != null) {
    final entries = <(LorcanaCard, num)>[
      for (final c in a.coreCards)
        if (byFullName[c.name.toLowerCase()] case final card?) (card, c.qty),
    ];
    if (entries.isNotEmpty) {
      opp = DeckStats.fromEntries(entries);
      basis.add('Les ${entries.length} cartes les plus jouées par « ${a.name} » '
          'dans ${a.decks} listes de tournoi récentes.');
    }
  }
  basis.add('Le profil général des encres ${opponent.name}.');

  // --- Résultats de tournois ---
  WinrateEvidence? evidence;
  if (meta != null && myArchetype != null && a != null) {
    final r = meta.matchup(myArchetype.name, a.name);
    if (r != null) {
      evidence = WinrateEvidence(r.wins, r.losses);
      basis.add('${r.games} matchs « ${myArchetype.name} » contre « ${a.name} » '
          'sur les ${meta.days} derniers jours (${meta.tournamentCount} tournois).');
    }
  }

  // --- Vitesse ---
  final myAvg = my.averageCost;
  final oppAvg = opp?.averageCost;
  final oppFaster = oppAvg != null
      ? oppAvg < myAvg - 0.3
      : opponent.inks.contains('Ruby') && myAvg > 3.6;
  if (oppAvg != null) {
    String f(double v) => v.toStringAsFixed(1).replaceAll('.', ',');
    if (oppFaster) {
      weaknesses.add('Il est plus rapide que toi (coût moyen ${f(oppAvg)} contre ${f(myAvg)}) : '
          'il va quêter avant que tes cartes clés n\'arrivent.');
      plan.add('Ralentis-le : défie ses premiers personnages dès qu\'ils sont épuisés, au lieu de quêter.');
    } else if (oppAvg > myAvg + 0.3) {
      strengths.add('Tu es plus rapide (coût moyen ${f(myAvg)} contre ${f(oppAvg)}) : '
          'prends l\'avance au lore avant ses grosses cartes.');
      plan.add('Quête à chaque tour dès que possible : chaque tour où il prépare sa fin de partie doit te rapporter du lore.');
    }
  }

  // --- Insaisissables ---
  final oppEvasive = opp?.keyword('Evasive') ?? 0;
  final myEvasive = my.keyword('Evasive');
  if (oppEvasive >= 6) {
    if (myEvasive + my.removal < 10) {
      weaknesses.add('Ses Insaisissables ($oppEvasive cartes) : tu as peu de moyens de les arrêter.');
      plan.add('Garde tes cartes de retrait pour ses Insaisissables qui rapportent le plus de lore.');
    } else {
      strengths.add('Tu as de quoi gérer ses Insaisissables (${myEvasive.round()} Insaisissables, ${my.removal.round()} retraits).');
    }
  } else if (myEvasive >= 6 && oppEvasive <= 2) {
    strengths.add('Tes Insaisissables (${myEvasive.round()}) seront difficiles à arrêter pour lui.');
  }

  // --- Retrait adverse ---
  final oppRemoval = opp?.removal ?? 0;
  if (oppRemoval >= 8) {
    final ward = my.keyword('Ward');
    plan.add("Il a beaucoup de retrait : n'investis pas tout dans un seul personnage, pose plusieurs menaces à la fois.");
    if (ward >= 4) strengths.add('Tes personnages avec Protection (${ward.round()}) échappent à une partie de son retrait.');
  }
  if ((opp?.keyword('Bodyguard') ?? 0) >= 4) {
    plan.add('Ses Gardes du corps obligent à les défier en premier : utilise tes actions de retrait pour passer.');
  }
  if ((opp?.songs ?? 0) >= 8) {
    plan.add('Il joue beaucoup de chansons : chaque personnage qu\'il garde prêt peut chanter, retire ses chanteurs.');
  }

  // --- Points du deck lui-même ---
  if (my.removal >= 8) strengths.add('Ton retrait (${my.removal.round()} cartes) répond à ses menaces clés.');
  if (my.draw >= 8 && !oppFaster) strengths.add('Ta pioche te donnera l\'avantage si la partie dure.');
  if (my.early < 10 && oppFaster) {
    weaknesses.add('Peu de cartes à 1-2 (${my.early.round()}) pour suivre son rythme.');
  }

  // --- Encres ---
  for (final ink in opponent.inks) {
    final p = inkProfiles[ink];
    if (p != null) plan.add('${_inkFr[ink]} : ${p.howToPlay}');
  }

  // --- Menaces et réponses ---
  final threats = <Threat>[];
  if (a != null) {
    final keyChars = [
      for (final c in a.coreCards)
        if (byFullName[c.name.toLowerCase()] case final card? when card.isCharacter) (card, c.playRate ?? 0),
    ]..sort((x, y) => y.$2.compareTo(x.$2) != 0
        ? y.$2.compareTo(x.$2)
        : (y.$1.lore ?? 0) - (x.$1.lore ?? 0));
    for (final (card, _) in keyChars.take(4)) {
      final answers = <LorcanaCard>[
        for (final (c, _) in my.entries)
          if (c.isCharacter &&
              (c.strength ?? 0) >= (card.willpower ?? 99) &&
              (!card.hasKeyword('Evasive') || c.hasKeyword('Evasive')))
            c,
        for (final (c, _) in my.entries)
          if (!c.isCharacter && c.removes) c,
      ];
      answers.sort((x, y) => (x.cost ?? 0) - (y.cost ?? 0));
      threats.add(Threat(card, answers.take(4).toList()));
    }
    final unanswered = threats.where((t) => t.answers.isEmpty).map((t) => t.card.fullName).toList();
    if (unanswered.isNotEmpty) {
      weaknesses.add('Rien dans ton deck ne gère facilement : ${unanswered.join(', ')}.');
    }
  }

  // --- Méta ---
  if (evidence != null) {
    switch (evidence.verdict) {
      case 'favorable':
        strengths.add('En tournoi, ton archétype gagne ce matchup : ${evidence.summary}');
      case 'defavorable':
        weaknesses.add('En tournoi, ton archétype perd ce matchup : ${evidence.summary}');
      default:
        if (evidence.reliability != Reliability.insufficient) {
          plan.add('En tournoi, aucun avantage net ne ressort : ${evidence.summary}');
        }
    }
  }

  // --- Mulligan ---
  final keep = <LorcanaCard>[];
  final toss = <LorcanaCard>[];
  final maxKeepCost = oppFaster ? 2 : 3;
  final seen = <String>{};
  for (final (c, q) in [...my.entries]..sort((x, y) => (x.$1.cost ?? 0) - (y.$1.cost ?? 0))) {
    if (!seen.add(c.fullName)) continue;
    final cost = c.cost ?? 0;
    final answersThreat = threats.any((t) => t.answers.contains(c));
    if ((cost >= 1 && cost <= maxKeepCost && q >= 2) || (answersThreat && cost <= 4)) {
      keep.add(c);
    } else if (cost >= (oppFaster ? 5 : 6)) {
      toss.add(c);
    }
  }
  final notes = oppFaster
      ? 'Contre un deck plus rapide : garde 3 ou 4 cartes encrables et au moins deux cartes jouables avant le tour 3. Renvoie tout ce qui coûte 5 ou plus.'
      : 'Contre un deck plus lent : une main avec de l\'encre et une carte à 2 ou 3 suffit. Tu peux garder une carte chère si elle est décisive dans ce matchup.';

  if (strengths.isEmpty) strengths.add('Pas d\'avantage clair repéré dans les listes : la partie se jouera sur la pioche et les décisions.');
  if (weaknesses.isEmpty) weaknesses.add('Pas de faiblesse claire repérée dans les listes.');

  return MatchupPlan(
    opponent: opponent,
    evidence: evidence,
    basis: basis,
    strengths: strengths,
    weaknesses: weaknesses,
    plan: plan,
    keep: keep.take(8).toList(),
    toss: toss.take(6).toList(),
    mulliganNotes: notes,
    threats: threats,
    opponentFaster: oppFaster,
  );
}

/// Forces et faiblesses de l'archétype du joueur selon le méta : ses
/// matchups avec assez de données, du meilleur au pire.
List<(String, WinrateEvidence)> metaMatchups(CoachMeta meta, Archetype mine) {
  final row = meta.matchups[mine.name] ?? const {};
  final list = [
    for (final e in row.entries)
      if (e.key != mine.name) (e.key, WinrateEvidence(e.value.wins, e.value.losses)),
  ]..sort((x, y) => y.$2.winrate.compareTo(x.$2.winrate));
  return list;
}
