import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../app_scope.dart';
import '../models/coach.dart';
import '../models/deck.dart';
import '../models/lorcana_card.dart';
import '../widgets/coach_widgets.dart';

/// Entraînement sur un deck : mulligans sur des mains tirées au hasard, et
/// situations de jeu à résoudre, avec correction et score.
class TrainingScreen extends StatefulWidget {
  const TrainingScreen({super.key, required this.deckId, this.opponent, this.initialTab = 0});

  final String deckId;
  final String? opponent;
  final int initialTab;

  @override
  State<TrainingScreen> createState() => _TrainingScreenState();
}

class _TrainingScreenState extends State<TrainingScreen> {
  Future<List<LorcanaCard>>? _cards;
  Map<String, LorcanaCard> _byId = const {};
  String? _opponent;

  @override
  void initState() {
    super.initState();
    _opponent = widget.opponent;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _cards ??= AppScope.of(context).api.allCards().then((all) {
      if (mounted) setState(() => _byId = {for (final c in all) c.id: c});
      return all;
    });
  }

  @override
  Widget build(BuildContext context) {
    final scope = AppScope.of(context);
    final deck = scope.decks.byId(widget.deckId);
    if (deck == null) {
      return Scaffold(appBar: AppBar(), body: const Center(child: Text('Deck introuvable')));
    }
    final opponents = [for (final a in scope.coach.meta?.archetypes ?? const <Archetype>[]) a.name];
    if (_opponent != null && _opponent!.isNotEmpty && !opponents.contains(_opponent)) {
      opponents.insert(0, _opponent!);
    }
    final opponentPicker = DropdownButtonFormField<String>(
      initialValue: _opponent ?? '',
      isExpanded: true,
      decoration: const InputDecoration(labelText: 'Adversaire', border: OutlineInputBorder(), isDense: true),
      items: [
        const DropdownMenuItem(value: '', child: Text('Inconnu / au hasard')),
        for (final o in opponents) DropdownMenuItem(value: o, child: Text(o, overflow: TextOverflow.ellipsis)),
      ],
      onChanged: (v) => setState(() => _opponent = v),
    );

    return DefaultTabController(
      length: 2,
      initialIndex: widget.initialTab,
      child: Scaffold(
        appBar: AppBar(
          title: Text('Entraînement · ${deck.name}', overflow: TextOverflow.ellipsis),
          bottom: const TabBar(tabs: [Tab(text: 'Mulligan'), Tab(text: 'Situations')]),
        ),
        body: _byId.isEmpty
            ? const Center(child: CircularProgressIndicator())
            : TabBarView(children: [
                _MulliganDrill(deck: deck, byId: _byId, opponent: _opponent, opponentPicker: opponentPicker),
                _ScenarioDrill(deck: deck, byId: _byId, opponent: _opponent, opponentPicker: opponentPicker),
              ]),
      ),
    );
  }
}

/// Mise en page commune : centrée, largeur limitée, défilante.
class _Page extends StatelessWidget {
  const _Page({required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 800),
          child: ListView(padding: const EdgeInsets.fromLTRB(16, 12, 16, 32), children: children),
        ),
      );
}

class _ErrorText extends StatelessWidget {
  const _ErrorText(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Text(text, style: TextStyle(color: Theme.of(context).colorScheme.error)),
      );
}

String? _signInError(BuildContext context) {
  final account = AppScope.of(context).account;
  return account.client == null || !account.signedIn ? 'Connecte-toi (onglet Compte) pour utiliser le coach.' : null;
}

// ---------------------------------------------------------------- Mulligan

class _MulliganDrill extends StatefulWidget {
  const _MulliganDrill({required this.deck, required this.byId, required this.opponent, required this.opponentPicker});
  final Deck deck;
  final Map<String, LorcanaCard> byId;
  final String? opponent;
  final Widget opponentPicker;

  @override
  State<_MulliganDrill> createState() => _MulliganDrillState();
}

class _MulliganDrillState extends State<_MulliganDrill> with AutomaticKeepAliveClientMixin {
  final _random = Random();
  List<LorcanaCard> _hand = const [];
  final _toss = <int>{};
  bool _first = true;
  DrillResult? _result;
  bool _busy = false;
  String? _error;
  List<int> _scores = const [];

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    _deal();
    _loadScores();
  }

  Future<void> _loadScores() async {
    final scores = await AppScope.of(context).coach.progress.drillScores(widget.deck.id);
    if (mounted) setState(() => _scores = scores);
  }

  void _deal() {
    setState(() {
      _hand = [
        for (final id in drawHand(widget.deck.cards, 7, _random))
          ?widget.byId[id],
      ]..sort((a, b) => (a.cost ?? 99).compareTo(b.cost ?? 99));
      _toss.clear();
      _result = null;
      _error = null;
      _first = _random.nextBool();
    });
  }

  Future<void> _submit() async {
    final scope = AppScope.of(context);
    final signIn = _signInError(context);
    if (signIn != null) return setState(() => _error = signIn);
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final answer = await scope.coach.call(
        client: scope.account.client!,
        mode: 'mulligan_drill',
        deck: widget.deck,
        byId: widget.byId,
        opponent: widget.opponent,
        extra: {
          'drill': {
            'hand': [for (final c in _hand) c.fullName],
            'toss': [for (final i in _toss) _hand[i].fullName],
            'first': _first,
          },
        },
      );
      final result = DrillResult.fromJson(answer);
      await scope.coach.progress.addDrillScore(widget.deck.id, result.score);
      await _loadScores();
      if (mounted) setState(() => _result = result);
    } catch (e) {
      if (mounted) setState(() => _error = '$e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final theme = Theme.of(context);
    final recent = _scores.length > 10 ? _scores.sublist(_scores.length - 10) : _scores;
    final average = recent.isEmpty ? null : recent.reduce((a, b) => a + b) / recent.length;
    final result = _result;

    return _Page(children: [
      Text(
        "Voici une main de départ tirée de ton deck. Touche les cartes que tu renverrais au mulligan, "
        'puis valide : le coach note ton choix et explique la main idéale.',
        style: theme.textTheme.bodyMedium,
      ),
      if (average != null) ...[
        const SizedBox(height: 8),
        Text(
          'Ta moyenne sur les ${recent.length} dernières mains : '
          '${average.toStringAsFixed(1).replaceAll('.', ',')}/10 (${_scores.length} mains au total)',
          style: theme.textTheme.labelLarge?.copyWith(color: theme.colorScheme.primary),
        ),
      ],
      const SizedBox(height: 12),
      widget.opponentPicker,
      const SizedBox(height: 12),
      SegmentedButton<bool>(
        segments: const [
          ButtonSegment(value: true, label: Text('Je commence')),
          ButtonSegment(value: false, label: Text('Je joue second')),
        ],
        selected: {_first},
        onSelectionChanged: result == null ? (s) => setState(() => _first = s.first) : null,
      ),
      const SizedBox(height: 12),
      for (final (i, card) in _hand.indexed)
        Card(
          margin: const EdgeInsets.symmetric(vertical: 3),
          color: _toss.contains(i) ? theme.colorScheme.errorContainer.withValues(alpha: 0.5) : null,
          child: ListTile(
            dense: true,
            leading: CostBadge(card),
            title: Text(card.fullName,
                style: _toss.contains(i) ? const TextStyle(decoration: TextDecoration.lineThrough) : null),
            subtitle: Text([
              if (card.strength != null) '${card.strength}/${card.willpower ?? '?'}',
              if (card.lore != null) '${card.lore} lore',
              card.inkwell ? 'encrable' : 'non encrable',
            ].join(' · ')),
            trailing: Icon(_toss.contains(i) ? Icons.undo : Icons.swap_horiz),
            onTap: result != null || _busy
                ? null
                : () => setState(() => _toss.contains(i) ? _toss.remove(i) : _toss.add(i)),
          ),
        ),
      const SizedBox(height: 12),
      if (result == null)
        FilledButton.icon(
          onPressed: _busy || _hand.isEmpty ? null : _submit,
          icon: _busy
              ? const SizedBox.square(dimension: 18, child: CircularProgressIndicator(strokeWidth: 2))
              : const Icon(Icons.check),
          label: Text(_toss.isEmpty ? 'Je garde tout' : 'Je renvoie ${_toss.length} carte${_toss.length > 1 ? 's' : ''}'),
        ),
      if (_error != null) _ErrorText(_error!),
      if (result != null) ...[
        _ScoreBanner(score: result.score, title: result.title),
        const SizedBox(height: 8),
        if (result.verdict.isNotEmpty) Text(result.verdict, style: theme.textTheme.bodyLarge),
        const SizedBox(height: 8),
        _Bullets(title: 'À garder', items: result.keep, icon: Icons.check_circle_outline),
        _Bullets(title: 'À renvoyer', items: result.toss, icon: Icons.swap_horiz),
        if (result.explanation.isNotEmpty) ...[
          Text('Pourquoi', style: theme.textTheme.titleSmall),
          const SizedBox(height: 4),
          Text(result.explanation),
          const SizedBox(height: 8),
        ],
        if (result.tip.isNotEmpty) _Tip(result.tip),
        const SizedBox(height: 12),
        FilledButton.icon(onPressed: _deal, icon: const Icon(Icons.casino_outlined), label: const Text('Nouvelle main')),
      ] else
        TextButton.icon(onPressed: _busy ? null : _deal, icon: const Icon(Icons.casino_outlined), label: const Text('Tirer une autre main')),
    ]);
  }
}

// --------------------------------------------------------------- Situations

class _ScenarioDrill extends StatefulWidget {
  const _ScenarioDrill({required this.deck, required this.byId, required this.opponent, required this.opponentPicker});
  final Deck deck;
  final Map<String, LorcanaCard> byId;
  final String? opponent;
  final Widget opponentPicker;

  @override
  State<_ScenarioDrill> createState() => _ScenarioDrillState();
}

class _ScenarioDrillState extends State<_ScenarioDrill> with AutomaticKeepAliveClientMixin {
  Scenario? _scenario;
  int? _picked;
  bool _busy = false;
  String? _error;
  (int, int) _record = (0, 0);

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    _loadRecord();
  }

  Future<void> _loadRecord() async {
    final record = await AppScope.of(context).coach.progress.scenarioRecord(widget.deck.id);
    if (mounted) setState(() => _record = record);
  }

  Future<void> _next() async {
    final scope = AppScope.of(context);
    final signIn = _signInError(context);
    if (signIn != null) return setState(() => _error = signIn);
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final seen = await scope.coach.progress.seenScenarios(widget.deck.id);
      final answer = await scope.coach.call(
        client: scope.account.client!,
        mode: 'scenario',
        deck: widget.deck,
        byId: widget.byId,
        opponent: widget.opponent,
        extra: {'seen': seen},
      );
      final scenario = Scenario.fromJson(answer);
      await scope.coach.progress.addSeenScenario(widget.deck.id, scenario.title);
      if (mounted) {
        setState(() {
          _scenario = scenario;
          _picked = null;
        });
      }
    } catch (e) {
      if (mounted) setState(() => _error = '$e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _pick(int i) async {
    final scenario = _scenario!;
    setState(() => _picked = i);
    await AppScope.of(context).coach.progress.addScenario(widget.deck.id, i == scenario.best);
    await _loadRecord();
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final theme = Theme.of(context);
    final scenario = _scenario;
    final (ok, total) = _record;

    final nextButton = FilledButton.icon(
      onPressed: _busy ? null : _next,
      icon: _busy
          ? const SizedBox.square(dimension: 18, child: CircularProgressIndicator(strokeWidth: 2))
          : const Icon(Icons.psychology_alt_outlined),
      label: Text(scenario == null ? 'Me donner une situation' : 'Situation suivante'),
    );

    return _Page(children: [
      Text(
        'Le coach te met dans une situation de partie avec ton deck. Choisis la meilleure action, '
        'il te corrige et te donne le principe à retenir.',
        style: theme.textTheme.bodyMedium,
      ),
      if (total > 0) ...[
        const SizedBox(height: 8),
        Text('Bonnes réponses : $ok sur $total',
            style: theme.textTheme.labelLarge?.copyWith(color: theme.colorScheme.primary)),
      ],
      const SizedBox(height: 12),
      widget.opponentPicker,
      const SizedBox(height: 12),
      if (scenario == null) nextButton,
      if (_error != null) _ErrorText(_error!),
      if (scenario != null) ...[
        Text(scenario.title, style: theme.textTheme.titleMedium),
        const SizedBox(height: 6),
        Text(scenario.situation),
        const SizedBox(height: 8),
        _Bullets(title: 'Ta main', items: scenario.hand, icon: Icons.back_hand_outlined),
        _Bullets(title: 'Ton plateau', items: scenario.myBoard, icon: Icons.person_outline),
        _Bullets(title: "Plateau de l'adversaire", items: scenario.oppBoard, icon: Icons.person),
        Text('Que fais-tu ?', style: theme.textTheme.titleSmall),
        const SizedBox(height: 6),
        for (final (i, option) in scenario.options.indexed)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 3),
            child: OutlinedButton(
              style: OutlinedButton.styleFrom(
                alignment: Alignment.centerLeft,
                padding: const EdgeInsets.all(12),
                backgroundColor: _picked == null
                    ? null
                    : i == scenario.best
                        ? Colors.green.withValues(alpha: 0.18)
                        : i == _picked
                            ? theme.colorScheme.errorContainer.withValues(alpha: 0.6)
                            : null,
              ),
              onPressed: _picked == null ? () => _pick(i) : null,
              child: Row(children: [
                if (_picked != null && i == scenario.best)
                  const Padding(padding: EdgeInsets.only(right: 8), child: Icon(Icons.check, color: Colors.green))
                else if (_picked == i)
                  Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: Icon(Icons.close, color: theme.colorScheme.error)),
                Expanded(child: Text(option)),
              ]),
            ),
          ),
        if (_picked != null) ...[
          const SizedBox(height: 8),
          Text(_picked == scenario.best ? 'Bien joué !' : 'Pas tout à fait.',
              style: theme.textTheme.titleMedium?.copyWith(
                  color: _picked == scenario.best ? Colors.green : theme.colorScheme.error)),
          const SizedBox(height: 4),
          Text(scenario.explanation),
          const SizedBox(height: 8),
          if (scenario.tip.isNotEmpty) _Tip(scenario.tip),
          const SizedBox(height: 12),
          nextButton,
        ],
      ],
    ]);
  }
}

// ----------------------------------------------------------------- Widgets

class _ScoreBanner extends StatelessWidget {
  const _ScoreBanner({required this.score, required this.title});
  final int score;
  final String title;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = score >= 8
        ? Colors.green
        : score >= 5
            ? Colors.orange
            : theme.colorScheme.error;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Row(children: [
          CircleAvatar(
            radius: 24,
            backgroundColor: color.withValues(alpha: 0.2),
            child: Text('$score/10', style: TextStyle(fontWeight: FontWeight.w800, color: color)),
          ),
          const SizedBox(width: 12),
          Expanded(child: Text(title, style: theme.textTheme.titleMedium)),
        ]),
      ),
    );
  }
}

class _Bullets extends StatelessWidget {
  const _Bullets({required this.title, required this.items, required this.icon});
  final String title;
  final List<String> items;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) return const SizedBox.shrink();
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Icon(icon, size: 18, color: theme.colorScheme.primary),
          const SizedBox(width: 6),
          Text(title, style: theme.textTheme.titleSmall),
        ]),
        const SizedBox(height: 2),
        for (final item in items)
          Padding(padding: const EdgeInsets.only(left: 24, top: 2), child: Text('• $item')),
      ]),
    );
  }
}

class _Tip extends StatelessWidget {
  const _Tip(this.text);
  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      color: theme.colorScheme.secondaryContainer,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Icon(Icons.lightbulb_outline),
          const SizedBox(width: 8),
          Expanded(child: Text('À retenir : $text')),
        ]),
      ),
    );
  }
}
