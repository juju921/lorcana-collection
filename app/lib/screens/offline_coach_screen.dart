import 'dart:math';

import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../app_scope.dart';
import '../data/rules_lessons.dart';
import '../models/coach.dart';
import '../models/deck.dart';
import '../models/deck_doctor.dart';
import '../models/lorcana_card.dart';
import '../models/matchup_coach.dart';
import '../theme.dart';
import '../widgets/filter_panel.dart' show inkColors, inkLabels;
import 'card_detail_screen.dart';
import 'deck_builder_screen.dart';
import 'decks_screen.dart';
import 'rules_lesson_screen.dart';

enum OfflineCoachTab { rules, build, deck, matchups }

/// Coach qui marche sans connexion : règles du jeu, aide à la construction,
/// analyse d'un deck et plan de jeu par matchup. Tout est calculé sur
/// l'appareil ; le méta des tournois est la dernière copie téléchargée.
class OfflineCoachScreen extends StatefulWidget {
  const OfflineCoachScreen({super.key, this.deckId, this.tab = OfflineCoachTab.rules});

  final String? deckId;
  final OfflineCoachTab tab;

  @override
  State<OfflineCoachScreen> createState() => _OfflineCoachScreenState();
}

class _OfflineCoachScreenState extends State<OfflineCoachScreen> {
  Future<List<LorcanaCard>>? _cards;
  String? _deckId;

  @override
  void initState() {
    super.initState();
    _deckId = widget.deckId;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_cards == null) {
      final scope = AppScope.of(context);
      _cards = scope.api.allCards();
      scope.coach.loadMeta();
    }
  }

  @override
  Widget build(BuildContext context) {
    final scope = AppScope.of(context);
    return DefaultTabController(
      length: 4,
      initialIndex: widget.tab.index,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Coach'),
          bottom: const TabBar(
            isScrollable: true,
            tabAlignment: TabAlignment.start,
            tabs: [
              Tab(icon: Icon(Icons.school_outlined), text: 'Règles'),
              Tab(icon: Icon(Icons.construction_outlined), text: 'Construire'),
              Tab(icon: Icon(Icons.analytics_outlined), text: 'Mon deck'),
              Tab(icon: Icon(Icons.compare_arrows), text: 'Matchups'),
            ],
          ),
        ),
        body: FutureBuilder<List<LorcanaCard>>(
          future: _cards,
          builder: (context, snap) {
            final all = snap.data;
            return ListenableBuilder(
              listenable: Listenable.merge([scope.decks, scope.coach]),
              builder: (context, _) {
                final decks = scope.decks.decks;
                if (_deckId == null || scope.decks.byId(_deckId!) == null) {
                  _deckId = decks.firstOrNull?.id;
                }
                Widget needCards(Widget Function(List<LorcanaCard>) child) {
                  if (all != null) return child(all);
                  if (snap.hasError) {
                    return const _Message(
                      icon: Icons.cloud_off,
                      text: "Les cartes n'ont pas encore été téléchargées sur cet appareil. "
                          'Ouvre l\'app une fois avec une connexion : ensuite, le coach marche hors ligne.',
                    );
                  }
                  return const Center(child: CircularProgressIndicator());
                }

                final selector = _DeckSelector(
                  decks: decks,
                  selected: _deckId,
                  onChanged: (id) => setState(() => _deckId = id),
                );
                return TabBarView(children: [
                  const _RulesTab(),
                  _BuildTab(onAnalyze: () => DefaultTabController.of(context).animateTo(2)),
                  needCards((all) => _DeckTab(all: all, deckId: _deckId, selector: selector)),
                  needCards((all) => _MatchupTab(all: all, deckId: _deckId, selector: selector)),
                ]);
              },
            );
          },
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Éléments communs
// ---------------------------------------------------------------------------

class _Page extends StatelessWidget {
  const _Page({required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 820),
          child: ListView(padding: const EdgeInsets.fromLTRB(16, 12, 16, 40), children: children),
        ),
      );
}

class _Message extends StatelessWidget {
  const _Message({required this.icon, required this.text, this.action});
  final IconData icon;
  final String text;
  final Widget? action;

  @override
  Widget build(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Icon(icon, size: 44),
            const SizedBox(height: 12),
            Text(text, textAlign: TextAlign.center),
            if (action != null) ...[const SizedBox(height: 16), action!],
          ]),
        ),
      );
}

class _Section extends StatelessWidget {
  const _Section(this.title, this.children, {this.icon, this.color});
  final String title;
  final List<Widget> children;
  final IconData? icon;
  final Color? color;

  @override
  Widget build(BuildContext context) => Card(
        margin: const EdgeInsets.symmetric(vertical: 6),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              if (icon != null) ...[Icon(icon, size: 20, color: color), const SizedBox(width: 8)],
              Expanded(child: Text(title, style: Theme.of(context).textTheme.titleMedium)),
            ]),
            const SizedBox(height: 8),
            ...children,
          ]),
        ),
      );
}

class _Bullet extends StatelessWidget {
  const _Bullet(this.text, {this.title});
  final String text;
  final String? title;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 3),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('•  '),
          Expanded(
            child: title == null
                ? Text(text)
                : Text.rich(TextSpan(children: [
                    TextSpan(text: '$title. ', style: const TextStyle(fontWeight: FontWeight.w700)),
                    TextSpan(text: text),
                  ])),
          ),
        ]),
      );
}

/// Source et fiabilité d'une analyse, affichées sous chaque bloc.
class _Basis extends StatelessWidget {
  const _Basis(this.lines);
  final List<String> lines;

  @override
  Widget build(BuildContext context) {
    final style = Theme.of(context).textTheme.bodySmall?.copyWith(color: Colors.white60);
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('Sur quoi repose ce conseil', style: style?.copyWith(fontWeight: FontWeight.w700)),
        for (final l in lines) Text('· $l', style: style),
      ]),
    );
  }
}

class _CardChip extends StatelessWidget {
  const _CardChip(this.card);
  final LorcanaCard card;

  @override
  Widget build(BuildContext context) => ActionChip(
        avatar: CircleAvatar(
          backgroundColor: inkColors[card.allInks.firstOrNull] ?? Colors.grey,
          child: Text('${card.cost ?? '-'}',
              style: const TextStyle(color: Colors.black, fontSize: 11, fontWeight: FontWeight.bold)),
        ),
        label: Text(card.fullName, overflow: TextOverflow.ellipsis),
        onPressed: () => Navigator.of(context)
            .push(MaterialPageRoute(builder: (_) => CardDetailScreen(card: card))),
      );
}

class _DeckSelector extends StatelessWidget {
  const _DeckSelector({required this.decks, required this.selected, required this.onChanged});
  final List<Deck> decks;
  final String? selected;
  final ValueChanged<String?> onChanged;

  @override
  Widget build(BuildContext context) => DropdownButtonFormField<String>(
        initialValue: selected,
        isExpanded: true,
        decoration: const InputDecoration(labelText: 'Deck', border: OutlineInputBorder()),
        items: [
          for (final d in decks)
            DropdownMenuItem(value: d.id, child: Text('${d.name} (${d.size} cartes)', overflow: TextOverflow.ellipsis)),
        ],
        onChanged: onChanged,
      );
}

String _pct(double p) => '${(p * 100).round()} %';

Future<void> _createDeck(BuildContext context) async {
  final result = await showDeckDialog(context, askInks: true);
  if (result == null || !context.mounted) return;
  final deck = AppScope.of(context).decks.create(result.name, result.format);
  Navigator.of(context).push(MaterialPageRoute(
    builder: (_) => DeckBuilderScreen(deckId: deck.id, initialInks: result.inks),
  ));
}

Widget _noDeck(BuildContext context) => _Message(
      icon: Icons.layers_outlined,
      text: "Tu n'as pas encore de deck. Crée-en un pour que le coach l'analyse.",
      action: FilledButton.icon(
        onPressed: () => _createDeck(context),
        icon: const Icon(Icons.add),
        label: const Text('Créer un deck'),
      ),
    );

// ---------------------------------------------------------------------------
// Règles
// ---------------------------------------------------------------------------

const rulesDoneKey = 'offline_rules_done';

class _RulesTab extends StatefulWidget {
  const _RulesTab();

  @override
  State<_RulesTab> createState() => _RulesTabState();
}

class _RulesTabState extends State<_RulesTab> {
  Set<int> _done = const {};

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final p = await SharedPreferences.getInstance();
    final done = (p.getStringList(rulesDoneKey) ?? const []).map(int.parse).toSet();
    if (mounted) setState(() => _done = done);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final next = [for (var i = 0; i < rulesLessons.length; i++) i].where((i) => !_done.contains(i)).firstOrNull;
    return _Page(children: [
      Text('Apprends les règles de Disney Lorcana en ${rulesLessons.length} courtes leçons, '
          'chacune suivie d\'un petit quiz. Tout est disponible sans connexion.'),
      const SizedBox(height: 12),
      Text('${_done.length} leçon${_done.length > 1 ? 's' : ''} terminée${_done.length > 1 ? 's' : ''} sur ${rulesLessons.length}',
          style: theme.textTheme.labelLarge),
      const SizedBox(height: 6),
      LinearProgressIndicator(
        value: _done.length / rulesLessons.length,
        minHeight: 8,
        borderRadius: BorderRadius.circular(4),
      ),
      const SizedBox(height: 12),
      for (final (i, lesson) in rulesLessons.indexed)
        Card(
          margin: const EdgeInsets.symmetric(vertical: 3),
          child: ListTile(
            leading: CircleAvatar(
              backgroundColor: _done.contains(i)
                  ? Colors.green.withValues(alpha: 0.2)
                  : i == next
                      ? theme.colorScheme.primaryContainer
                      : null,
              child: _done.contains(i) ? const Icon(Icons.check, color: Colors.green) : Text('${i + 1}'),
            ),
            title: Text(lesson.title),
            subtitle: Text(i == next ? 'Prochaine leçon · ${lesson.summary}' : lesson.summary),
            trailing: const Icon(Icons.chevron_right),
            onTap: () async {
              await Navigator.of(context).push(MaterialPageRoute(
                builder: (_) => RulesLessonScreen(index: i),
              ));
              _load();
            },
          ),
        ),
    ]);
  }
}

// ---------------------------------------------------------------------------
// Construire
// ---------------------------------------------------------------------------

class _BuildTab extends StatelessWidget {
  const _BuildTab({required this.onAnalyze});
  final VoidCallback onAnalyze;

  @override
  Widget build(BuildContext context) {
    return _Page(children: [
      const _Section('Les règles à respecter', icon: Icons.rule, [
        _Bullet('au moins 60 cartes ; joue 60 pile pour piocher plus souvent tes meilleures cartes.', title: '60 cartes'),
        _Bullet('une ou deux encres, pas plus.', title: '2 encres maximum'),
        _Bullet('par carte (même nom et même version).', title: '4 exemplaires maximum'),
        _Bullet('Core Constructed n\'accepte que les sets récents ; Infinity accepte presque tout.', title: 'Le format'),
      ]),
      const _Section('La méthode en 5 étapes', icon: Icons.format_list_numbered, [
        _Bullet('Choisis un plan : aller vite (agressif), contrôler le plateau (midrange) ou survivre puis gagner en fin de partie (contrôle).', title: '1. Un plan de jeu'),
        _Bullet('Choisis deux encres qui servent ce plan (voir leurs profils plus bas).', title: '2. Deux encres'),
        _Bullet('Pose une base de cartes à 1-2-3 d\'encre en 4 exemplaires : ce sont elles qui te font démarrer.', title: '3. La courbe'),
        _Bullet('Ajoute pioche (4 à 8 cartes) et retrait (6 à 10) pour ne pas tomber à court ni subir les menaces adverses.', title: '4. Pioche et réponses'),
        _Bullet('Analyse le deck dans l\'onglet « Mon deck », tire des mains de départ et ajuste.', title: '5. Tester'),
      ]),
      const _Section('Les repères chiffrés (deck de 60)', icon: Icons.straighten, [
        _Bullet('42 ou plus, pour encrer chaque tour.', title: 'Cartes encrables'),
        _Bullet('12 à 22 (16 ou plus pour un deck agressif).', title: 'Coût 1 et 2'),
        _Bullet('28 ou plus (22 pour un deck contrôle) : ce sont eux qui quêtent.', title: 'Personnages'),
        _Bullet('6 au maximum (10 pour un deck contrôle).', title: 'Coût 7 et plus'),
        _Bullet('4 ou plus.', title: 'Pioche'),
        _Bullet('8 ou plus (4 pour un deck agressif).', title: 'Retrait'),
      ]),
      _Section('Les six encres', icon: Icons.palette_outlined, [
        for (final e in inkProfiles.entries)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Padding(
                padding: const EdgeInsets.only(top: 3),
                child: CircleAvatar(radius: 8, backgroundColor: inkColors[e.key]),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(inkLabels[e.key] ?? e.key, style: const TextStyle(fontWeight: FontWeight.w700)),
                  Text(e.value.style),
                ]),
              ),
            ]),
          ),
      ]),
      const SizedBox(height: 8),
      Wrap(spacing: 10, runSpacing: 10, children: [
        FilledButton.icon(
          style: FilledButton.styleFrom(backgroundColor: AppTheme.gold, foregroundColor: AppTheme.night),
          onPressed: () => _createDeck(context),
          icon: const Icon(Icons.add),
          label: const Text('Créer un deck'),
        ),
        OutlinedButton.icon(
          onPressed: onAnalyze,
          icon: const Icon(Icons.analytics_outlined),
          label: const Text('Analyser un deck'),
        ),
      ]),
    ]);
  }
}

// ---------------------------------------------------------------------------
// Mon deck
// ---------------------------------------------------------------------------

class _DeckTab extends StatefulWidget {
  const _DeckTab({required this.all, required this.deckId, required this.selector});
  final List<LorcanaCard> all;
  final String? deckId;
  final Widget selector;

  @override
  State<_DeckTab> createState() => _DeckTabState();
}

class _DeckTabState extends State<_DeckTab> {
  final _random = Random();
  List<LorcanaCard>? _hand;

  @override
  void didUpdateWidget(covariant _DeckTab old) {
    super.didUpdateWidget(old);
    if (old.deckId != widget.deckId) _hand = null;
  }

  @override
  Widget build(BuildContext context) {
    final scope = AppScope.of(context);
    final deck = widget.deckId == null ? null : scope.decks.byId(widget.deckId!);
    if (deck == null) return _noDeck(context);
    final theme = Theme.of(context);
    final byId = {for (final c in widget.all) c.id: c};
    final report = analyzeDeck(deck, byId, FormatRules(widget.all));
    final s = report.stats;
    final size = s.size.round();
    final keepCount = [
      for (final (c, q) in s.entries)
        if (report.keepCards.contains(c)) q,
    ].fold<num>(0, (a, b) => a + b).round();
    final meta = scope.coach.meta;
    final mine = closestArchetype(s, meta);

    return _Page(children: [
      widget.selector,
      const SizedBox(height: 8),
      // Note et style
      Card(
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(children: [
            SizedBox(
              width: 64,
              height: 64,
              child: Stack(alignment: Alignment.center, children: [
                CircularProgressIndicator(
                  value: report.score / 100,
                  strokeWidth: 6,
                  color: report.score >= 75
                      ? Colors.green
                      : report.score >= 50
                          ? Colors.orange
                          : Colors.red,
                ),
                Text('${report.score}', style: theme.textTheme.titleLarge),
              ]),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(report.style.label, style: theme.textTheme.titleMedium),
                const SizedBox(height: 4),
                Text(report.style.plan),
              ]),
            ),
          ]),
        ),
      ),
      if (report.weaknesses.isNotEmpty)
        _Section('À améliorer', icon: Icons.error_outline, color: Colors.orange, [
          for (final a in report.weaknesses) _Bullet(a.detail, title: a.title),
        ]),
      if (report.strengths.isNotEmpty)
        _Section('Points forts', icon: Icons.check_circle_outline, color: Colors.green, [
          for (final a in report.strengths) _Bullet(a.detail, title: a.title),
        ]),
      if (report.tips.isNotEmpty)
        _Section('Idées', icon: Icons.lightbulb_outline, color: AppTheme.gold, [
          for (final a in report.tips) _Bullet(a.detail, title: a.title),
        ]),
      _Section('Objectifs de construction', icon: Icons.checklist, [
        for (final t in report.targets)
          Tooltip(
            message: t.why,
            child: ListTile(
              dense: true,
              contentPadding: EdgeInsets.zero,
              leading: Icon(t.ok ? Icons.check_circle : Icons.radio_button_unchecked,
                  color: t.ok ? Colors.green : Colors.orange),
              title: Text(t.label),
              subtitle: Text('Objectif : ${t.range}'),
              trailing: Text('${t.value.round()}', style: theme.textTheme.titleMedium),
            ),
          ),
        const _Basis(['La liste de ton deck, analysée sur ton appareil.',
          'Des repères généraux de construction (pas de statistiques de tournoi).']),
      ]),
      // Mulligan
      _Section('Main de départ (mulligan)', icon: Icons.style_outlined, [
        const Text('Garde une main avec 3 ou 4 cartes encrables et au moins deux cartes jouables '
            'avant le tour 4. Renvoie les cartes à 6 ou plus. Les cartes à chercher :'),
        const SizedBox(height: 8),
        Wrap(spacing: 6, runSpacing: 6, children: [for (final c in report.keepCards) _CardChip(c)]),
        if (size >= 7 && keepCount > 0) ...[
          const SizedBox(height: 8),
          Text('Chance d\'avoir au moins une de ces cartes dans ta main de 7 : '
              '${_pct(chanceAtLeastOne(size, keepCount, 7))}, environ '
              '${_pct(chanceWithMulligan(size, keepCount, 7))} avec le mulligan.'),
        ],
        const SizedBox(height: 12),
        FilledButton.tonalIcon(
          onPressed: size < 7 ? null : () => setState(() => _hand = drawOpeningHand(s, _random)),
          icon: const Icon(Icons.casino_outlined),
          label: Text(_hand == null ? 'Tirer une main de départ' : 'Tirer une autre main'),
        ),
        if (_hand != null) _HandView(hand: _hand!),
      ]),
      // Méta
      _Section('Selon le méta des tournois', icon: Icons.emoji_events_outlined, [
        ..._metaLines(context, meta, mine),
      ]),
    ]);
  }

  List<Widget> _metaLines(BuildContext context, CoachMeta? meta, (Archetype, double)? mine) {
    final scope = AppScope.of(context);
    if (meta == null) {
      return [
        Text(scope.coach.loading
            ? 'Chargement du méta...'
            : 'Données insuffisantes : le méta des tournois n\'a pas encore été téléchargé sur cet appareil. '
                'Il le sera à la prochaine connexion, puis restera disponible hors ligne.'),
      ];
    }
    final basis = [
      'Méta publié ${meta.updatedAt == null ? '' : 'le ${_date(meta.updatedAt!)} '}: ${meta.deckCount} listes, '
          '${meta.tournamentCount} tournois, ${meta.days} derniers jours.',
      if (scope.coach.metaOffline) 'Copie gardée sur l\'appareil (pas de connexion).',
    ];
    if (mine == null) {
      return [
        const Text('Ton deck ne ressemble assez à aucun archétype joué en tournoi : '
            'pas de comparaison possible. Tu peux quand même préparer tes matchups dans l\'onglet « Matchups ».'),
        _Basis(basis),
      ];
    }
    final (a, sim) = mine;
    final overall = WinrateEvidence(a.wins, a.losses);
    final matchups = metaMatchups(meta, a).where((m) => m.$2.reliability != Reliability.insufficient).toList();
    final good = matchups.where((m) => m.$2.verdict == 'favorable').toList();
    final bad = matchups.where((m) => m.$2.verdict == 'defavorable').toList();
    return [
      Text('Ton deck ressemble à « ${a.name} » (${(sim * 100).round()} % des cartes clés en commun).'),
      const SizedBox(height: 6),
      _Bullet('${a.share.toStringAsFixed(1).replaceAll('.', ',')} % des listes de tournoi.', title: 'Présence'),
      _Bullet(overall.summary, title: 'Résultats'),
      if (good.isNotEmpty)
        _Bullet(good.map((m) => '${m.$1} (${m.$2.winrate.round()} %)').join(', '), title: 'Matchups favorables'),
      if (bad.isNotEmpty)
        _Bullet(bad.map((m) => '${m.$1} (${m.$2.winrate.round()} %)').join(', '), title: 'Matchups difficiles'),
      if (good.isEmpty && bad.isEmpty)
        const _Bullet('aucun matchup ne ressort nettement avec assez de matchs pour conclure.', title: 'Matchups'),
      _Basis([...basis, 'Un matchup n\'est dit favorable ou difficile que si l\'intervalle de confiance à 95 % exclut 50 % ; '
          'sous $minGamesForStats matchs, on n\'affiche pas de taux.']),
    ];
  }
}

String _date(DateTime d) {
  final l = d.toLocal();
  return '${l.day.toString().padLeft(2, '0')}/${l.month.toString().padLeft(2, '0')}/${l.year}';
}

class _HandView extends StatelessWidget {
  const _HandView({required this.hand});
  final List<LorcanaCard> hand;

  @override
  Widget build(BuildContext context) {
    final verdict = judgeHand(hand);
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Wrap(spacing: 6, runSpacing: 6, children: [
          for (final c in [...hand]..sort((a, b) => (a.cost ?? 0) - (b.cost ?? 0)))
            Chip(
              avatar: CircleAvatar(
                backgroundColor: inkColors[c.allInks.firstOrNull] ?? Colors.grey,
                child: Text('${c.cost ?? '-'}',
                    style: const TextStyle(color: Colors.black, fontSize: 11, fontWeight: FontWeight.bold)),
              ),
              label: Text('${c.fullName}${c.inkwell ? '' : ' (non encrable)'}'),
            ),
        ]),
        const SizedBox(height: 8),
        Row(children: [
          Icon(verdict.keep ? Icons.thumb_up_alt_outlined : Icons.replay,
              color: verdict.keep ? Colors.green : Colors.orange),
          const SizedBox(width: 8),
          Text(verdict.keep ? 'À garder' : 'Mulligan conseillé',
              style: Theme.of(context).textTheme.titleSmall),
        ]),
        for (final r in verdict.reasons) _Bullet(r),
        if (verdict.putBack.isNotEmpty)
          _Bullet(verdict.putBack.map((c) => c.fullName).join(', '), title: 'À remettre sous le deck'),
      ]),
    );
  }
}

// ---------------------------------------------------------------------------
// Matchups
// ---------------------------------------------------------------------------

class _MatchupTab extends StatefulWidget {
  const _MatchupTab({required this.all, required this.deckId, required this.selector});
  final List<LorcanaCard> all;
  final String? deckId;
  final Widget selector;

  @override
  State<_MatchupTab> createState() => _MatchupTabState();
}

class _MatchupTabState extends State<_MatchupTab> {
  String? _archetype;
  final Set<String> _inks = {};

  @override
  Widget build(BuildContext context) {
    final scope = AppScope.of(context);
    final deck = widget.deckId == null ? null : scope.decks.byId(widget.deckId!);
    if (deck == null) return _noDeck(context);
    final theme = Theme.of(context);
    final meta = scope.coach.meta;
    final archetypes = meta?.archetypes ?? const <Archetype>[];
    final byId = {for (final c in widget.all) c.id: c};
    final report = analyzeDeck(deck, byId, FormatRules(widget.all));
    final mine = closestArchetype(report.stats, meta);

    Opponent? opponent;
    final arch = archetypes.where((a) => a.name == _archetype).firstOrNull;
    if (arch != null) {
      opponent = Opponent.archetype(arch);
    } else if (_inks.isNotEmpty) {
      opponent = Opponent.inks(_inks.toList());
    }
    final plan = opponent == null
        ? null
        : planMatchup(
            mine: report,
            opponent: opponent,
            byFullName: cardsByFullName(widget.all),
            meta: meta,
            myArchetype: mine?.$1,
          );

    return _Page(children: [
      widget.selector,
      const SizedBox(height: 12),
      Text('Contre quel deck ?', style: theme.textTheme.titleSmall),
      const SizedBox(height: 6),
      if (archetypes.isNotEmpty) ...[
        Text('Decks joués en tournoi', style: theme.textTheme.bodySmall),
        const SizedBox(height: 4),
        Wrap(spacing: 6, runSpacing: 6, children: [
          for (final a in archetypes.take(16))
            ChoiceChip(
              showCheckmark: false,
              avatar: Row(mainAxisSize: MainAxisSize.min, children: [
                for (final i in a.inks) CircleAvatar(radius: 5, backgroundColor: inkColors[i]),
              ]),
              label: Text(a.name),
              selected: _archetype == a.name,
              onSelected: (v) => setState(() {
                _archetype = v ? a.name : null;
                _inks.clear();
              }),
            ),
        ]),
        const SizedBox(height: 10),
      ] else
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Text(
            scope.coach.loading
                ? 'Chargement du méta...'
                : 'Données insuffisantes : aucun méta de tournoi sur cet appareil pour l\'instant. '
                    'Choisis les encres de ton adversaire pour un plan de jeu général.',
            style: theme.textTheme.bodySmall,
          ),
        ),
      Text('Ou par encres (1 ou 2)', style: theme.textTheme.bodySmall),
      const SizedBox(height: 4),
      Wrap(spacing: 6, runSpacing: 6, children: [
        for (final ink in inkColors.keys)
          FilterChip(
            avatar: CircleAvatar(backgroundColor: inkColors[ink], radius: 7),
            label: Text(inkLabels[ink]!),
            selected: _inks.contains(ink),
            onSelected: !_inks.contains(ink) && _inks.length >= deckMaxInks
                ? null
                : (v) => setState(() {
                      v ? _inks.add(ink) : _inks.remove(ink);
                      _archetype = null;
                    }),
          ),
      ]),
      const SizedBox(height: 8),
      if (plan == null)
        const Padding(
          padding: EdgeInsets.all(16),
          child: Text('Choisis un adversaire pour voir tes forces, tes faiblesses, '
              'le plan de jeu et la main de départ à garder.', textAlign: TextAlign.center),
        )
      else
        ..._planView(context, plan),
    ]);
  }

  List<Widget> _planView(BuildContext context, MatchupPlan plan) {
    final ev = plan.evidence;
    final (label, color) = switch (ev?.verdict) {
      'favorable' => ('Matchup favorable en tournoi', Colors.green),
      'defavorable' => ('Matchup difficile en tournoi', Colors.red),
      _ when ev != null && ev.reliability != Reliability.insufficient =>
        ('Pas d\'avantage net en tournoi', Colors.blueGrey),
      _ => ('Données insuffisantes pour ce matchup', Colors.blueGrey),
    };
    return [
      Card(
        color: color.withValues(alpha: 0.15),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('Contre ${plan.opponent.name}', style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 4),
            Text(label, style: TextStyle(color: color, fontWeight: FontWeight.w700)),
            const SizedBox(height: 4),
            Text(ev?.summary ??
                'Aucun résultat de tournoi entre ton archétype et ce deck : les conseils ci-dessous viennent '
                    'de la comparaison des listes et des profils d\'encre.'),
            if (plan.opponent.inks.isNotEmpty)
              for (final ink in plan.opponent.inks)
                if (inkProfiles[ink] case final p?)
                  _Bullet(p.threats, title: 'Ce qu\'il faut craindre (${inkLabels[ink]})'),
          ]),
        ),
      ),
      _Section('Tes forces', icon: Icons.trending_up, color: Colors.green, [
        for (final s in plan.strengths) _Bullet(s),
      ]),
      _Section('Tes faiblesses', icon: Icons.trending_down, color: Colors.orange, [
        for (final s in plan.weaknesses) _Bullet(s),
      ]),
      _Section('Comment t\'adapter', icon: Icons.route_outlined, color: AppTheme.gold, [
        for (final s in plan.plan) _Bullet(s),
      ]),
      if (plan.threats.isNotEmpty)
        _Section('Ses cartes clés et tes réponses', icon: Icons.shield_outlined, [
          for (final t in plan.threats)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                _CardChip(t.card),
                Padding(
                  padding: const EdgeInsets.only(left: 8, top: 4),
                  child: t.answers.isEmpty
                      ? const Text('Pas de réponse directe dans ton deck : il faudra gagner la course au lore.')
                      : Wrap(spacing: 6, runSpacing: 6, crossAxisAlignment: WrapCrossAlignment.center, children: [
                          const Text('Réponses :'),
                          for (final c in t.answers) _CardChip(c),
                        ]),
                ),
              ]),
            ),
        ]),
      _Section('Main de départ pour ce matchup', icon: Icons.style_outlined, [
        Text(plan.mulliganNotes),
        if (plan.keep.isNotEmpty) ...[
          const SizedBox(height: 8),
          const Text('À garder', style: TextStyle(fontWeight: FontWeight.w700)),
          const SizedBox(height: 4),
          Wrap(spacing: 6, runSpacing: 6, children: [for (final c in plan.keep) _CardChip(c)]),
        ],
        if (plan.toss.isNotEmpty) ...[
          const SizedBox(height: 8),
          const Text('À renvoyer', style: TextStyle(fontWeight: FontWeight.w700)),
          const SizedBox(height: 4),
          Wrap(spacing: 6, runSpacing: 6, children: [for (final c in plan.toss) _CardChip(c)]),
        ],
        _Basis(plan.basis),
      ]),
    ];
  }
}
