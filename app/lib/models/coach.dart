/// Données du coach IA : méta des tournois récents et réponses du coach.
library;

import 'dart:math';

import 'deck.dart';
import 'lorcana_card.dart';

class MetaCard {
  MetaCard(this.name, this.qty, {this.playRate});
  final String name;
  final num qty;

  /// Pourcentage des listes de l'archétype qui jouent la carte.
  final num? playRate;
}

class MetaDeck {
  MetaDeck({this.player, this.tournament, this.date, this.rank, this.players, this.record, required this.cards});
  final String? player;
  final String? tournament;
  final String? date;
  final int? rank;
  final int? players;
  final String? record;
  final List<MetaCard> cards;

  /// Liste texte importable dans un deck (« 4 Elsa - Snow Queen »).
  String get listText => cards.map((c) => '${c.qty} ${c.name}').join('\n');

  factory MetaDeck.fromJson(Map<String, dynamic> j) => MetaDeck(
        player: j['player'] as String?,
        tournament: j['tournament'] as String?,
        date: j['date'] as String?,
        rank: (j['rank'] as num?)?.toInt(),
        players: (j['players'] as num?)?.toInt(),
        record: j['record'] as String?,
        cards: [
          for (final c in (j['cards'] as List? ?? const []))
            MetaCard('${c['name']}', (c['qty'] as num?) ?? 1),
        ],
      );
}

/// Importance d'un tournoi (voir coach/lib/meta.dart).
enum EventTier { major, qualifier, local }

extension EventTierLabel on EventTier {
  String get label => switch (this) {
        EventTier.major => 'Majeurs',
        EventTier.qualifier => 'Qualificatifs',
        EventTier.local => 'Locaux',
      };

  String get description => switch (this) {
        EventTier.major => 'Championnat du monde, Disney Lorcana Challenge, championnats',
        EventTier.qualifier => 'CCQ, Set Championships et tournois de 64 joueurs ou plus',
        EventTier.local => 'Boutiques et ligues',
      };
}

/// Bilan d'un archétype dans une catégorie de tournois.
class TierStats {
  const TierStats({this.decks = 0, this.wins = 0, this.losses = 0, this.top8 = 0});
  final int decks;
  final int wins;
  final int losses;
  final int top8;
  double? get winrate => wins + losses == 0 ? null : wins / (wins + losses) * 100;
}

class Archetype {
  Archetype({
    required this.name,
    required this.inks,
    required this.share,
    required this.decks,
    this.winrate,
    this.wins = 0,
    this.losses = 0,
    this.top8 = 0,
    this.tournamentWins = 0,
    this.coreCards = const [],
    this.sampleDecks = const [],
    this.weightedWinrate,
    this.byTier = const {},
  });

  final String name;

  /// Winrate pondéré : majeurs x3, qualificatifs x2, locaux x1.
  final double? weightedWinrate;
  final Map<EventTier, TierStats> byTier;
  final List<String> inks;
  final double share;
  final int decks;
  final double? winrate;
  final int wins;
  final int losses;
  final int top8;
  final int tournamentWins;
  final List<MetaCard> coreCards;
  final List<MetaDeck> sampleDecks;

  /// Palier simple : part de méta et conversion en top 8.
  String get tier {
    final conversion = decks == 0 ? 0 : top8 / decks;
    if (share >= 8 && conversion >= 0.15) return 'S';
    if (share >= 4) return 'A';
    if (share >= 1.5) return 'B';
    return 'C';
  }

  factory Archetype.fromJson(Map<String, dynamic> j) => Archetype(
        name: '${j['name']}',
        inks: [for (final i in (j['inks'] as List? ?? const [])) '$i'],
        share: (j['share'] as num?)?.toDouble() ?? 0,
        decks: (j['decks'] as num?)?.toInt() ?? 0,
        winrate: (j['winrate'] as num?)?.toDouble(),
        wins: (j['wins'] as num?)?.toInt() ?? 0,
        losses: (j['losses'] as num?)?.toInt() ?? 0,
        top8: (j['top8'] as num?)?.toInt() ?? 0,
        tournamentWins: (j['wins_tournament'] as num?)?.toInt() ?? 0,
        coreCards: [
          for (final c in (j['coreCards'] as List? ?? const []))
            MetaCard('${c['name']}', (c['avgQty'] as num?) ?? 1, playRate: c['playRate'] as num?),
        ],
        sampleDecks: [
          for (final d in (j['sampleDecks'] as List? ?? const []))
            MetaDeck.fromJson((d as Map).cast<String, dynamic>()),
        ],
        weightedWinrate: (j['weightedWinrate'] as num?)?.toDouble(),
        byTier: {
          for (final t in EventTier.values)
            if ((j['byTier'] as Map?)?[t.name] case final Map m)
              t: TierStats(
                decks: (m['decks'] as num?)?.toInt() ?? 0,
                wins: (m['wins'] as num?)?.toInt() ?? 0,
                losses: (m['losses'] as num?)?.toInt() ?? 0,
                top8: (m['top8'] as num?)?.toInt() ?? 0,
              ),
        },
      );
}

/// Bilan d'un archétype contre un autre.
class MatchupRecord {
  const MatchupRecord(this.wins, this.losses);
  final int wins;
  final int losses;
  int get games => wins + losses;
  double? get winrate => games == 0 ? null : wins / games * 100;
}

class CoachMeta {
  CoachMeta({
    this.updatedAt,
    required this.format,
    required this.days,
    required this.deckCount,
    required this.tournamentCount,
    required this.archetypes,
    required this.matchups,
    this.tournamentsByTier = const {},
  });

  final Map<EventTier, int> tournamentsByTier;

  final DateTime? updatedAt;
  final String format;
  final int days;
  final int deckCount;
  final int tournamentCount;
  final List<Archetype> archetypes;
  final Map<String, Map<String, MatchupRecord>> matchups;

  MatchupRecord? matchup(String a, String b) => matchups[a]?[b];

  factory CoachMeta.fromJson(Map<String, dynamic> j) {
    final matchups = <String, Map<String, MatchupRecord>>{};
    (j['matchups'] as Map? ?? const {}).forEach((a, row) {
      matchups['$a'] = {
        for (final e in (row as Map).entries)
          '${e.key}': MatchupRecord(
            ((e.value as Map)['wins'] as num?)?.toInt() ?? 0,
            ((e.value as Map)['losses'] as num?)?.toInt() ?? 0,
          ),
      };
    });
    return CoachMeta(
      updatedAt: DateTime.tryParse('${j['updatedAt']}'),
      format: '${j['format'] ?? 'core'}',
      days: (j['days'] as num?)?.toInt() ?? 90,
      deckCount: (j['decks'] as num?)?.toInt() ?? 0,
      tournamentCount: (j['tournaments'] as List?)?.length ?? 0,
      archetypes: [
        for (final a in (j['archetypes'] as List? ?? const []))
          Archetype.fromJson((a as Map).cast<String, dynamic>()),
      ],
      matchups: matchups,
      tournamentsByTier: {
        for (final t in EventTier.values)
          if ((j['tiers'] as Map?)?[t.name] case final num n) t: n.toInt(),
      },
    );
  }
}

enum CoachMode { matchup, build, question }

class CoachSection {
  CoachSection(this.title, this.items);
  final String title;
  final List<String> items;
}

class DeckChange {
  DeckChange({required this.add, required this.qty, required this.card, required this.reason});
  final bool add;
  final int qty;
  final String card;
  final String reason;
}

/// Réponse structurée du coach (voir supabase/functions/coach).
class CoachAnswer {
  CoachAnswer({
    required this.title,
    required this.summary,
    required this.verdict,
    required this.sections,
    required this.keep,
    required this.toss,
    required this.mulliganNotes,
    required this.deckChanges,
    required this.basis,
  });

  final String title;
  final String summary;
  final String verdict;
  final List<CoachSection> sections;
  final List<String> keep;
  final List<String> toss;
  final String mulliganNotes;
  final List<DeckChange> deckChanges;
  final String basis;

  bool get hasMulligan => keep.isNotEmpty || toss.isNotEmpty || mulliganNotes.isNotEmpty;

  String? get verdictLabel => switch (verdict) {
        'favorable' => 'Matchup favorable',
        'equilibre' => 'Matchup équilibré',
        'defavorable' => 'Matchup défavorable',
        _ => null,
      };

  static List<String> _strings(Object? v) => [for (final s in (v as List? ?? const [])) '$s'];

  factory CoachAnswer.fromJson(Map<String, dynamic> j) {
    final m = (j['mulligan'] as Map?) ?? const {};
    return CoachAnswer(
      title: '${j['title'] ?? 'Conseil du coach'}',
      summary: '${j['summary'] ?? ''}',
      verdict: '${j['verdict'] ?? 'non_applicable'}',
      sections: [
        for (final s in (j['sections'] as List? ?? const []))
          CoachSection('${s['title']}', _strings(s['items'])),
      ],
      keep: _strings(m['keep']),
      toss: _strings(m['toss']),
      mulliganNotes: '${m['notes'] ?? ''}',
      deckChanges: [
        for (final c in (j['deckChanges'] as List? ?? const []))
          DeckChange(
            add: c['action'] == 'add',
            qty: (c['qty'] as num?)?.toInt() ?? 1,
            card: '${c['card']}',
            reason: '${c['reason'] ?? ''}',
          ),
      ],
      basis: '${j['basis'] ?? ''}',
    );
  }

  /// Texte court gardé dans l'historique de conversation.
  String get asHistory => [
        title,
        summary,
        for (final s in sections) '${s.title} : ${s.items.join(' ; ')}',
        if (hasMulligan) 'Mulligan : garder ${keep.join(', ')} ; renvoyer ${toss.join(', ')}. $mulliganNotes',
        for (final c in deckChanges) '${c.add ? '+' : '-'}${c.qty} ${c.card}',
      ].join('\n');
}

/// Applique les changements proposés par le coach aux cartes d'un deck.
/// Renvoie les cartes non reconnues.
List<String> applyDeckChanges(
    Map<String, int> cards, List<DeckChange> changes, List<LorcanaCard> allCards) {
  final unknown = <String>[];
  final byId = {for (final c in allCards) c.id: c};
  String norm(String s) => s.toLowerCase().replaceAll(RegExp(r'[’‘`]'), "'").trim();
  for (final ch in changes) {
    if (ch.add) {
      final (found, missing) = parseDeckList('${ch.qty} ${ch.card}', allCards);
      if (missing.isNotEmpty) unknown.add(ch.card);
      found.forEach((id, q) => cards[id] = (cards[id] ?? 0) + q);
    } else {
      var left = ch.qty;
      final ids = [
        for (final id in cards.keys)
          if (byId[id] != null && norm(byId[id]!.fullName) == norm(ch.card)) id,
      ];
      if (ids.isEmpty) unknown.add(ch.card);
      for (final id in ids) {
        final take = left < cards[id]! ? left : cards[id]!;
        cards[id] = cards[id]! - take;
        left -= take;
        if (cards[id] == 0) cards.remove(id);
        if (left == 0) break;
      }
    }
  }
  return unknown;
}

/// Tire [n] cartes au hasard dans un deck (ids répétés selon les quantités).
List<String> drawHand(Map<String, int> cards, int n, Random random) {
  final pool = [
    for (final e in cards.entries)
      for (var i = 0; i < e.value; i++) e.key,
  ]..shuffle(random);
  return pool.take(n).toList();
}

/// Correction d'un exercice de mulligan.
class DrillResult {
  DrillResult({
    required this.score,
    required this.title,
    required this.verdict,
    required this.keep,
    required this.toss,
    required this.explanation,
    required this.tip,
  });

  final int score;
  final String title;
  final String verdict;
  final List<String> keep;
  final List<String> toss;
  final String explanation;
  final String tip;

  factory DrillResult.fromJson(Map<String, dynamic> j) => DrillResult(
        score: ((j['score'] as num?)?.toInt() ?? 0).clamp(0, 10),
        title: '${j['title'] ?? 'Ton mulligan'}',
        verdict: '${j['verdict'] ?? ''}',
        keep: CoachAnswer._strings(j['keep']),
        toss: CoachAnswer._strings(j['toss']),
        explanation: '${j['explanation'] ?? ''}',
        tip: '${j['tip'] ?? ''}',
      );
}

/// Situation de jeu à résoudre.
class Scenario {
  Scenario({
    required this.title,
    required this.situation,
    required this.myBoard,
    required this.oppBoard,
    required this.hand,
    required this.options,
    required this.best,
    required this.explanation,
    required this.tip,
  });

  final String title;
  final String situation;
  final List<String> myBoard;
  final List<String> oppBoard;
  final List<String> hand;
  final List<String> options;
  final int best;
  final String explanation;
  final String tip;

  factory Scenario.fromJson(Map<String, dynamic> j) {
    final options = CoachAnswer._strings(j['options']);
    return Scenario(
      title: '${j['title'] ?? 'Situation'}',
      situation: '${j['situation'] ?? ''}',
      myBoard: CoachAnswer._strings(j['myBoard']),
      oppBoard: CoachAnswer._strings(j['oppBoard']),
      hand: CoachAnswer._strings(j['hand']),
      options: options,
      best: ((j['best'] as num?)?.toInt() ?? 0).clamp(0, options.isEmpty ? 0 : options.length - 1),
      explanation: '${j['explanation'] ?? ''}',
      tip: '${j['tip'] ?? ''}',
    );
  }
}

class QuizQuestion {
  QuizQuestion(this.question, this.options, this.answer, this.explanation);
  final String question;
  final List<String> options;
  final int answer;
  final String explanation;
}

/// Leçon du parcours d'apprentissage d'un deck.
class Lesson {
  Lesson({required this.title, required this.intro, required this.sections, required this.quiz, required this.next});

  final String title;
  final String intro;
  final List<CoachSection> sections;
  final List<QuizQuestion> quiz;
  final String next;

  factory Lesson.fromJson(Map<String, dynamic> j) => Lesson(
        title: '${j['title'] ?? 'Leçon'}',
        intro: '${j['intro'] ?? ''}',
        sections: [
          for (final s in (j['sections'] as List? ?? const []))
            CoachSection('${s['title']}', CoachAnswer._strings(s['items'])),
        ],
        quiz: [
          for (final q in (j['quiz'] as List? ?? const []))
            if (CoachAnswer._strings(q['options']) case final options when options.isNotEmpty)
              QuizQuestion(
                '${q['question']}',
                options,
                ((q['answer'] as num?)?.toInt() ?? 0).clamp(0, options.length - 1),
                '${q['explanation'] ?? ''}',
              ),
        ],
        next: '${j['next'] ?? ''}',
      );
}

/// Sujets du parcours d'apprentissage : les bases, puis un par deck du méta.
List<String> lessonTopics(CoachMeta? meta) => [
      'Le rôle du deck et son plan pour gagner',
      'Les cartes clés et leurs synergies',
      "L'encre : quoi encrer, quand, et la courbe de coût",
      'Le mulligan : la main de départ idéale',
      'Les premiers tours (1 à 3)',
      'Le milieu et la fin de partie : quêter ou défier',
      for (final a in (meta?.archetypes ?? const <Archetype>[]).take(4)) 'Jouer contre ${a.name}',
    ];
