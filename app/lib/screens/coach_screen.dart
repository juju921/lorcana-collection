import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../app_scope.dart';
import '../models/coach.dart';
import '../models/deck.dart';
import '../models/lorcana_card.dart';
import '../theme.dart';
import '../widgets/coach_widgets.dart';
import 'deck_screen.dart';
import 'home_shell.dart';
import 'lessons_screen.dart';
import 'live_game_screen.dart';
import 'training_screen.dart';

const _inkdecksTournaments = 'https://inkdecks.com/lorcana-tournaments';
const _inkdecksWinrates = 'https://inkdecks.com/meta/winrate';
const _lorcanahunter = 'https://lorcanahunter.com/';

/// Choix « Plan de jeu général » dans la liste des adversaires.
const _general = '';

/// Coach IA : méta des tournois récents, et conseils de Claude sur le deck à
/// jouer, le mulligan et le plan de jeu d'un matchup.
class CoachScreen extends StatefulWidget {
  const CoachScreen({super.key, this.deckId});

  /// Deck présélectionné (ouvert depuis la fiche d'un deck).
  final String? deckId;

  @override
  State<CoachScreen> createState() => _CoachScreenState();
}

class _Turn {
  _Turn.user(this.text) : answer = null;
  _Turn.coach(CoachAnswer this.answer) : text = answer.asHistory;
  final String text;
  final CoachAnswer? answer;
  bool get fromUser => answer == null;
}

class _CoachScreenState extends State<CoachScreen> {
  Future<List<LorcanaCard>>? _cards;
  CoachMode _mode = CoachMode.matchup;
  String? _deckId;
  String? _opponent = _general;
  final _question = TextEditingController();
  final _followUp = TextEditingController();

  /// Texte d'une page InkDecks collé par le joueur (gardé pour les questions de suivi).
  final _pasted = TextEditingController();
  final _turns = <_Turn>[];
  final _scroll = ScrollController();
  bool _busy = false;
  String? _error;
  int? _remaining;

  /// Filtre des « decks du moment » par importance de tournoi (null : tous).
  EventTier? _tier;

  @override
  void initState() {
    super.initState();
    _deckId = widget.deckId;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final scope = AppScope.of(context);
    _cards ??= scope.api.allCards();
    scope.coach.loadMeta();
    _deckId ??= scope.decks.decks.firstOrNull?.id;
  }

  @override
  void dispose() {
    _question.dispose();
    _followUp.dispose();
    _pasted.dispose();
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _ask({String? followUp}) async {
    final scope = AppScope.of(context);
    final client = scope.account.client;
    if (client == null || !scope.account.signedIn) return;
    final all = await _cards ?? const <LorcanaCard>[];
    final byId = {for (final c in all) c.id: c};
    final deck = _deckId == null ? null : scope.decks.byId(_deckId!);
    final question = followUp ?? _question.text;
    if (_mode == CoachMode.question && question.trim().isEmpty && followUp == null) {
      setState(() => _error = 'Écris ta question au coach.');
      return;
    }
    final general = (_opponent ?? _general).isEmpty;
    if (_mode == CoachMode.matchup && followUp == null && general && deck == null) {
      setState(() => _error = 'Choisis ton deck pour avoir son plan de jeu, ou un deck adverse.');
      return;
    }
    final prompt = followUp ??
        switch (_mode) {
          CoachMode.matchup when general => 'Comment jouer ${deck?.name ?? 'mon deck'} ?',
          CoachMode.matchup => 'Comment jouer ${deck?.name ?? 'mon deck'} contre $_opponent ?',
          CoachMode.build => 'Quel deck jouer en ce moment ?',
          CoachMode.question => question,
        };
    final history = [for (final t in _turns) (fromUser: t.fromUser, text: t.text)];
    setState(() {
      _busy = true;
      _error = null;
      _turns.add(_Turn.user(prompt));
    });
    try {
      final r = await scope.coach.ask(
        client: client,
        mode: followUp != null ? CoachMode.question : _mode,
        deck: deck,
        byId: byId,
        opponent: _mode == CoachMode.matchup && !general ? _opponent : null,
        question: followUp ?? (_mode == CoachMode.matchup ? null : question),
        pasted: _pasted.text.length > 40000 ? _pasted.text.substring(0, 40000) : _pasted.text,
        history: history,
      );
      if (!mounted) return;
      setState(() {
        _turns.add(_Turn.coach(r.answer));
        _remaining = r.remaining;
        _followUp.clear();
      });
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (_scroll.hasClients) {
          _scroll.animateTo(_scroll.position.maxScrollExtent,
              duration: const Duration(milliseconds: 400), curve: Curves.easeOut);
        }
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _turns.removeLast();
        _error = '$e';
      });
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  List<Archetype> _tiered(CoachMeta meta, EventTier tier) => [
        for (final a in meta.archetypes)
          if ((a.byTier[tier]?.decks ?? 0) > 0) a,
      ]..sort((x, y) => y.byTier[tier]!.decks.compareTo(x.byTier[tier]!.decks));

  int _tierTotal(CoachMeta meta, EventTier tier) =>
      meta.archetypes.fold(0, (n, a) => n + (a.byTier[tier]?.decks ?? 0));

  void _prepareMatchup(String archetype) {
    Navigator.of(context).maybePop();
    setState(() {
      _mode = CoachMode.matchup;
      _opponent = archetype;
    });
    _scroll.animateTo(0, duration: const Duration(milliseconds: 300), curve: Curves.easeOut);
  }

  @override
  Widget build(BuildContext context) {
    final scope = AppScope.of(context);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Coach IA'),
        actions: [
          IconButton(
            tooltip: 'Recharger le méta',
            icon: const Icon(Icons.refresh),
            onPressed: () => scope.coach.loadMeta(force: true),
          ),
        ],
      ),
      body: ListenableBuilder(
        listenable: Listenable.merge([scope.coach, scope.account, scope.decks]),
        builder: (context, _) {
          final meta = scope.coach.meta;
          return Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 900),
              child: ListView(
                controller: _scroll,
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
                children: [
                  _MetaHeader(meta: meta, error: scope.coach.metaError, loading: scope.coach.loading),
                  const SizedBox(height: 12),
                  _progressCard(context),
                  const SizedBox(height: 12),
                  _askCard(context, meta),
                  for (final t in _turns) ...[
                    const SizedBox(height: 12),
                    t.fromUser
                        ? _UserBubble(t.text)
                        : CoachAnswerCard(answer: t.answer!, deckId: _deckId, cards: _cards),
                  ],
                  if (_busy) ...[
                    const SizedBox(height: 16),
                    const Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                      SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2)),
                      SizedBox(width: 12),
                      Text('Le coach analyse le méta…'),
                    ]),
                  ],
                  if (_turns.isNotEmpty && !_busy) ...[
                    const SizedBox(height: 12),
                    TextField(
                      controller: _followUp,
                      minLines: 1,
                      maxLines: 4,
                      textInputAction: TextInputAction.send,
                      onSubmitted: (v) => v.trim().isEmpty ? null : _ask(followUp: v),
                      decoration: InputDecoration(
                        border: const OutlineInputBorder(),
                        hintText: 'Une autre question au coach ? (ex. « Et si je commence second ? »)',
                        suffixIcon: IconButton(
                          icon: const Icon(Icons.send),
                          onPressed: () =>
                              _followUp.text.trim().isEmpty ? null : _ask(followUp: _followUp.text),
                        ),
                      ),
                    ),
                  ],
                  if (meta != null && meta.archetypes.isNotEmpty) ...[
                    const SizedBox(height: 24),
                    Text('Decks du moment', style: Theme.of(context).textTheme.titleLarge),
                    const SizedBox(height: 4),
                    Text(
                      'Classés par part de méta. Touche un deck pour voir ses cartes clés, '
                      'ses listes gagnantes et préparer le matchup.',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                    const SizedBox(height: 8),
                    Wrap(spacing: 6, runSpacing: 6, children: [
                      ChoiceChip(
                        label: const Text('Tous'),
                        selected: _tier == null,
                        onSelected: (_) => setState(() => _tier = null),
                      ),
                      for (final t in EventTier.values)
                        ChoiceChip(
                          label: Text(meta.tournamentsByTier[t] == null
                              ? t.label
                              : '${t.label} (${meta.tournamentsByTier[t]})'),
                          tooltip: t.description,
                          selected: _tier == t,
                          onSelected: (_) => setState(() => _tier = t),
                        ),
                    ]),
                    if (_tier != null) ...[
                      const SizedBox(height: 6),
                      Text(_tier!.description, style: Theme.of(context).textTheme.bodySmall),
                    ],
                    const SizedBox(height: 8),
                    if (_tier != null && _tiered(meta, _tier!).isEmpty)
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 12),
                        child: Text('Aucun deck pour ces tournois sur la période.'),
                      ),
                    for (final a in _tier == null ? meta.archetypes : _tiered(meta, _tier!))
                      _ArchetypeTile(
                        archetype: a,
                        tier: _tier,
                        tierTotal: _tier == null ? 0 : _tierTotal(meta, _tier!),
                        onTap: () => showModalBottomSheet<void>(
                          context: context,
                          isScrollControlled: true,
                          showDragHandle: true,
                          builder: (_) => _ArchetypeSheet(
                            archetype: a,
                            meta: meta,
                            cards: _cards,
                            onPrepare: () => _prepareMatchup(a.name),
                          ),
                        ),
                      ),
                  ],
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  /// Progresser sur un deck : partie en direct, entraînement, leçons.
  Widget _progressCard(BuildContext context) {
    final scope = AppScope.of(context);
    final theme = Theme.of(context);
    final decks = scope.decks.decks;
    final deckId = _deckId != null && scope.decks.byId(_deckId!) != null ? _deckId : null;
    final opponent = _opponent == _general ? null : _opponent;

    void open(Widget screen) {
      Navigator.push(context, MaterialPageRoute<void>(builder: (_) => screen));
    }

    Widget action(IconData icon, String title, String subtitle, Widget Function(String id) screen) => ListTile(
          contentPadding: EdgeInsets.zero,
          leading: CircleAvatar(
            backgroundColor: theme.colorScheme.primaryContainer,
            child: Icon(icon, color: theme.colorScheme.onPrimaryContainer),
          ),
          title: Text(title),
          subtitle: Text(subtitle),
          trailing: const Icon(Icons.chevron_right),
          enabled: deckId != null,
          onTap: deckId == null ? null : () => open(screen(deckId)),
        );

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            const Icon(Icons.school_outlined, color: AppTheme.gold),
            const SizedBox(width: 8),
            Expanded(child: Text('Progresser sur mon deck', style: theme.textTheme.titleMedium)),
          ]),
          const SizedBox(height: 12),
          if (decks.isEmpty)
            const Text('Crée un deck dans l\'onglet Decks pour que le coach t\'apprenne à le jouer.')
          else ...[
            DropdownButtonFormField<String?>(
              key: ValueKey('progress-$deckId'),
              initialValue: deckId,
              isExpanded: true,
              decoration: const InputDecoration(labelText: 'Deck à travailler', border: OutlineInputBorder()),
              items: [
                for (final d in decks)
                  DropdownMenuItem(value: d.id, child: Text('${d.name} · ${d.size} cartes', overflow: TextOverflow.ellipsis)),
              ],
              onChanged: (v) => setState(() => _deckId = v),
            ),
            const SizedBox(height: 4),
            action(Icons.sports_esports_outlined, 'Partie en direct',
                'Note ta main et le plateau, le coach te dit quoi jouer à chaque tour et pourquoi.',
                (id) => LiveGameScreen(deckId: id, opponent: opponent)),
            action(Icons.fitness_center, 'Entraînement',
                'Mulligans sur des mains au hasard et situations de jeu, avec une note.',
                (id) => TrainingScreen(deckId: id, opponent: opponent)),
            action(Icons.menu_book_outlined, 'Leçons',
                'Un parcours pas à pas pour maîtriser ton deck, avec un quiz à chaque leçon.',
                (id) => LessonsScreen(deckId: id)),
          ],
        ]),
      ),
    );
  }

  Widget _askCard(BuildContext context, CoachMeta? meta) {
    final scope = AppScope.of(context);
    final theme = Theme.of(context);
    final decks = scope.decks.decks;
    if (_deckId != null && scope.decks.byId(_deckId!) == null) _deckId = null;
    final opponents = [for (final a in meta?.archetypes ?? const <Archetype>[]) a.name];
    if (_opponent != null && _opponent != _general && !opponents.contains(_opponent)) {
      opponents.insert(0, _opponent!);
    }

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            const Icon(Icons.psychology_alt, color: AppTheme.gold),
            const SizedBox(width: 8),
            Expanded(child: Text('Demander au coach', style: theme.textTheme.titleMedium)),
            if (_remaining != null)
              Text('$_remaining question${_remaining! > 1 ? 's' : ''} restante${_remaining! > 1 ? 's' : ''} aujourd\'hui',
                  style: theme.textTheme.bodySmall),
          ]),
          const SizedBox(height: 12),
          LayoutBuilder(builder: (context, box) {
            // Sur téléphone : libellés seuls, sans icône, pour tenir sur une ligne.
            final roomy = box.maxWidth >= 480;
            Widget? icon(IconData i) => roomy ? Icon(i) : null;
            Widget label(String t) => Text(t, maxLines: 1, softWrap: false, overflow: TextOverflow.fade);
            return SegmentedButton<CoachMode>(
              showSelectedIcon: roomy,
              segments: [
                ButtonSegment(value: CoachMode.matchup, icon: icon(Icons.sports_kabaddi), label: label('Matchup')),
                ButtonSegment(value: CoachMode.build, icon: icon(Icons.emoji_events_outlined), label: label('Quoi jouer')),
                ButtonSegment(value: CoachMode.question, icon: icon(Icons.chat_bubble_outline), label: label('Question')),
              ],
              selected: {_mode},
              onSelectionChanged: (s) => setState(() => _mode = s.first),
            );
          }),
          const SizedBox(height: 12),
          DropdownButtonFormField<String?>(
            key: ValueKey('ask-$_deckId'),
            initialValue: _deckId,
            isExpanded: true,
            decoration: const InputDecoration(labelText: 'Mon deck', border: OutlineInputBorder()),
            items: [
              const DropdownMenuItem(value: null, child: Text('Aucun (conseil général)')),
              for (final d in decks)
                DropdownMenuItem(value: d.id, child: Text('${d.name} · ${d.size} cartes', overflow: TextOverflow.ellipsis)),
            ],
            onChanged: (v) => setState(() => _deckId = v),
          ),
          if (_mode == CoachMode.matchup) ...[
            const SizedBox(height: 12),
            if (opponents.isEmpty)
              TextField(
                decoration: const InputDecoration(
                  labelText: 'Deck adverse (vide : plan de jeu général)',
                  hintText: 'ex. Amber Steel',
                  border: OutlineInputBorder(),
                ),
                onChanged: (v) => _opponent = v.trim(),
              )
            else
              DropdownButtonFormField<String>(
                key: ValueKey(_opponent),
                initialValue: _opponent ?? _general,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'Contre', border: OutlineInputBorder()),
                items: [
                  const DropdownMenuItem(
                    value: _general,
                    child: Text('Plan de jeu général', overflow: TextOverflow.ellipsis),
                  ),
                  for (final o in opponents) DropdownMenuItem(value: o, child: Text(o, overflow: TextOverflow.ellipsis)),
                ],
                onChanged: (v) => setState(() => _opponent = v),
              ),
          ],
          const SizedBox(height: 12),
          TextField(
            controller: _question,
            minLines: 1,
            maxLines: 4,
            decoration: InputDecoration(
              border: const OutlineInputBorder(),
              labelText: _mode == CoachMode.question ? 'Ta question' : 'Précision (facultatif)',
              hintText: switch (_mode) {
                CoachMode.matchup => 'ex. Je joue en Bo1, je commence souvent second',
                CoachMode.build => 'ex. Je préfère les decks agressifs, budget 150 €',
                CoachMode.question => 'ex. Combien de cartes non encrables maximum ?',
              },
            ),
          ),
          const SizedBox(height: 4),
          ExpansionTile(
            tilePadding: EdgeInsets.zero,
            childrenPadding: const EdgeInsets.only(bottom: 8),
            initiallyExpanded: _pasted.text.isNotEmpty,
            title: Text(
              _pasted.text.isEmpty ? 'Ajouter des données InkDecks (facultatif)' : 'Données InkDecks ajoutées',
              style: theme.textTheme.bodyMedium,
            ),
            subtitle: Text(
              'Ouvre une page InkDecks, sélectionne tout, copie et colle ici : le coach analysera ces chiffres.',
              style: theme.textTheme.bodySmall,
            ),
            children: [
              Wrap(spacing: 8, runSpacing: 8, children: [
                for (final (label, url) in const [
                  ('Méta', 'https://inkdecks.com/lorcana-metagame'),
                  ('Winrates', _inkdecksWinrates),
                  ('Tournois', _inkdecksTournaments),
                ])
                  ActionChip(
                    avatar: const Icon(Icons.open_in_new, size: 16),
                    label: Text(label),
                    onPressed: () => launchUrl(Uri.parse(url)),
                  ),
                ActionChip(
                  avatar: const Icon(Icons.content_paste, size: 16),
                  label: const Text('Coller'),
                  onPressed: () async {
                    final data = await Clipboard.getData(Clipboard.kTextPlain);
                    if (data?.text != null) setState(() => _pasted.text = data!.text!);
                  },
                ),
                if (_pasted.text.isNotEmpty)
                  ActionChip(
                    avatar: const Icon(Icons.clear, size: 16),
                    label: const Text('Effacer'),
                    onPressed: () => setState(_pasted.clear),
                  ),
              ]),
              const SizedBox(height: 8),
              TextField(
                controller: _pasted,
                minLines: 3,
                maxLines: 8,
                onChanged: (_) => setState(() {}),
                decoration: InputDecoration(
                  border: const OutlineInputBorder(),
                  hintText: 'Colle ici le texte de la page',
                  helperText: _pasted.text.isEmpty
                      ? null
                      : '${_pasted.text.length} caractères${_pasted.text.length > 40000 ? ' (seuls les 40 000 premiers seront envoyés)' : ''}',
                ),
              ),
            ],
          ),
          if (_error != null) ...[
            const SizedBox(height: 8),
            Text(_error!, style: TextStyle(color: theme.colorScheme.error)),
          ],
          const SizedBox(height: 12),
          if (!scope.account.signedIn)
            OutlinedButton.icon(
              onPressed: () => openAccount(context),
              icon: const Icon(Icons.login),
              label: const Text('Connecte-toi pour utiliser le coach'),
            )
          else
            FilledButton.icon(
              onPressed: _busy ? null : () => _ask(),
              icon: const Icon(Icons.auto_awesome),
              label: const Text('Demander au coach'),
            ),
          const SizedBox(height: 8),
          Text(
            'Conseils générés par une IA (Claude) à partir des tournois récents. '
            'Les conseils de mulligan sont déduits des listes gagnantes : aucune plateforme ne publie les mains de départ.',
            style: theme.textTheme.bodySmall,
          ),
        ]),
      ),
    );
  }
}

class _MetaHeader extends StatelessWidget {
  const _MetaHeader({required this.meta, required this.error, required this.loading});

  final CoachMeta? meta;
  final String? error;
  final bool loading;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final m = meta;
    final date = m?.updatedAt?.toLocal();
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Méta compétitif', style: theme.textTheme.titleMedium),
          const SizedBox(height: 4),
          if (loading && m == null)
            const LinearProgressIndicator()
          else if (m != null)
            Text(
              '${m.format == 'infinity' ? 'Infinity' : 'Core'} · ${m.days} derniers jours · '
              '${m.deckCount} decks dans ${m.tournamentCount} tournois'
              '${date == null ? '' : ' · mis à jour le ${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}'}',
              style: theme.textTheme.bodyMedium,
            )
          else
            Text(error ?? 'Méta indisponible.', style: theme.textTheme.bodyMedium),
          const SizedBox(height: 4),
          Text('Source des chiffres : Lorcanahunter.', style: theme.textTheme.bodySmall),
          const SizedBox(height: 12),
          Wrap(spacing: 8, runSpacing: 8, children: [
            OutlinedButton.icon(
              onPressed: () => launchUrl(Uri.parse(_inkdecksTournaments)),
              icon: const Icon(Icons.open_in_new, size: 18),
              label: const Text('Tournois récents sur InkDecks'),
            ),
            OutlinedButton.icon(
              onPressed: () => launchUrl(Uri.parse(_inkdecksWinrates)),
              icon: const Icon(Icons.grid_on, size: 18),
              label: const Text('Matrice des winrates (InkDecks)'),
            ),
            TextButton.icon(
              onPressed: () => launchUrl(Uri.parse(_lorcanahunter)),
              icon: const Icon(Icons.open_in_new, size: 18),
              label: const Text('Lorcanahunter'),
            ),
          ]),
        ]),
      ),
    );
  }
}

class _ArchetypeTile extends StatelessWidget {
  const _ArchetypeTile({required this.archetype, required this.onTap, this.tier, this.tierTotal = 0});

  final Archetype archetype;
  final VoidCallback onTap;

  /// Catégorie de tournois affichée (null : toutes, avec winrate pondéré).
  final EventTier? tier;
  final int tierTotal;

  @override
  Widget build(BuildContext context) {
    final a = archetype;
    final tierColor = switch (a.tier) {
      'S' => AppTheme.gold,
      'A' => Colors.lightGreen,
      'B' => Colors.lightBlue,
      _ => Colors.grey,
    };
    return Card(
      child: ListTile(
        onTap: onTap,
        leading: CircleAvatar(
          backgroundColor: tierColor.withValues(alpha: 0.2),
          child: Text(a.tier, style: TextStyle(color: tierColor, fontWeight: FontWeight.w800)),
        ),
        title: Row(children: [
          InkDots(a.inks),
          const SizedBox(width: 6),
          Expanded(child: Text(a.name, overflow: TextOverflow.ellipsis)),
        ]),
        subtitle: Text(switch (tier) {
          null => [
              keepTogether('méta ${pct(a.share)}'),
              keepTogether('winrate ${pct(a.winrate)}'),
              if (a.weightedWinrate != null) keepTogether('pondéré ${pct(a.weightedWinrate)}'),
              keepTogether('${a.top8} top 8'),
              if (a.tournamentWins > 0) keepTogether('${a.tournamentWins} victoire${a.tournamentWins > 1 ? 's' : ''}'),
            ].join(' · '),
          final t => [
              keepTogether('${a.byTier[t]!.decks} decks'),
              if (tierTotal > 0) keepTogether('${pct(a.byTier[t]!.decks / tierTotal * 100)} de ces tournois'),
              keepTogether('winrate ${pct(a.byTier[t]!.winrate)}'),
              keepTogether('${a.byTier[t]!.top8} top 8'),
            ].join(' · '),
        }),
        trailing: const Icon(Icons.chevron_right),
      ),
    );
  }
}

class _ArchetypeSheet extends StatelessWidget {
  const _ArchetypeSheet({required this.archetype, required this.meta, required this.cards, required this.onPrepare});

  final Archetype archetype;
  final CoachMeta meta;
  final Future<List<LorcanaCard>>? cards;
  final VoidCallback onPrepare;

  Future<void> _createDeck(BuildContext context, MetaDeck list) async {
    final scope = AppScope.of(context);
    final all = await cards ?? const <LorcanaCard>[];
    final (found, unknown) = parseDeckList(list.listText, all);
    final deck = scope.decks.create(archetype.name, DeckFormat.values.firstWhere(
      (f) => f.name == meta.format,
      orElse: () => DeckFormat.core,
    ));
    scope.decks.update(deck, (d) => d.cards.addAll(found));
    if (!context.mounted) return;
    Navigator.of(context).pop();
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(unknown.isEmpty
          ? 'Deck « ${archetype.name} » créé.'
          : 'Deck créé, ${unknown.length} carte(s) non reconnue(s).'),
    ));
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => DeckScreen(deckId: deck.id)));
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final a = archetype;
    final matchups = [
      for (final o in meta.archetypes)
        if (meta.matchup(a.name, o.name) case final r? when r.games > 0) (o.name, r),
    ]..sort((x, y) => y.$2.games.compareTo(x.$2.games));

    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.85,
      maxChildSize: 0.95,
      builder: (context, controller) => ListView(
        controller: controller,
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 32),
        children: [
          Row(children: [
            InkDots(a.inks),
            const SizedBox(width: 8),
            Expanded(child: Text(a.name, style: theme.textTheme.titleLarge)),
          ]),
          const SizedBox(height: 8),
          Text([
            keepTogether('${a.decks} decks'),
            keepTogether('méta ${pct(a.share)}'),
            keepTogether('winrate ${pct(a.winrate)}'),
            if (a.wins + a.losses > 0) keepTogether('bilan ${a.wins}\u2011${a.losses}'),
            keepTogether('${a.top8} top 8'),
          ].join(' · ')),
          if (a.byTier.isNotEmpty) ...[
            const SizedBox(height: 12),
            Text('Par importance de tournoi', style: theme.textTheme.titleSmall),
            for (final t in EventTier.values)
              if (a.byTier[t] case final st?)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Row(children: [
                    SizedBox(width: 110, child: Text(t.label)),
                    Expanded(
                      child: Text([
                        keepTogether('${st.decks} decks'),
                        keepTogether('winrate ${pct(st.winrate)}'),
                        keepTogether('${st.top8} top 8'),
                      ].join(' · ')),
                    ),
                  ]),
                ),
            if (a.weightedWinrate != null)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                  'Winrate pondéré ${pct(a.weightedWinrate)} (${keepTogether('majeurs ×3')}, ${keepTogether('qualificatifs ×2')}, ${keepTogether('locaux ×1')})',
                  style: theme.textTheme.bodySmall,
                ),
              ),
          ],
          const SizedBox(height: 12),
          Wrap(spacing: 8, runSpacing: 8, children: [
            FilledButton.icon(
              onPressed: onPrepare,
              icon: const Icon(Icons.sports_kabaddi),
              label: const Text('Préparer ce matchup'),
            ),
            OutlinedButton.icon(
              onPressed: () => launchUrl(Uri.parse(_inkdecksWinrates)),
              icon: const Icon(Icons.open_in_new, size: 18),
              label: const Text('Voir sur InkDecks'),
            ),
          ]),
          if (matchups.isNotEmpty) ...[
            const SizedBox(height: 20),
            Text('Matchups mesurés', style: theme.textTheme.titleMedium),
            for (final (name, r) in matchups.take(10))
              ListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                title: Text('contre $name'),
                trailing: Text('${pct(r.winrate)} (${r.games} matchs)',
                    style: TextStyle(
                      color: (r.winrate ?? 50) >= 55
                          ? Colors.lightGreen
                          : (r.winrate ?? 50) <= 45
                              ? Colors.redAccent
                              : null,
                    )),
              ),
          ],
          if (a.coreCards.isNotEmpty) ...[
            const SizedBox(height: 20),
            Text('Cartes clés', style: theme.textTheme.titleMedium),
            const SizedBox(height: 4),
            for (final c in a.coreCards)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 2),
                child: Row(children: [
                  SizedBox(width: 44, child: Text('×${'${c.qty}'.replaceAll('.', ',')}')),
                  Expanded(child: Text(c.name)),
                  if (c.playRate != null) Text(pct(c.playRate), style: theme.textTheme.bodySmall),
                ]),
              ),
          ],
          for (final d in a.sampleDecks) ...[
            const SizedBox(height: 20),
            Text(
              [
                if (d.rank != null) d.rank == 1 ? '1er' : '${d.rank}e',
                if (d.players != null) 'sur ${d.players}',
                if (d.player != null) d.player!,
                if (d.record != null) '(${d.record})',
              ].join(' '),
              style: theme.textTheme.titleSmall,
            ),
            Text([d.tournament, d.date].whereType<String>().join(' · '), style: theme.textTheme.bodySmall),
            const SizedBox(height: 4),
            Text(d.listText),
            const SizedBox(height: 8),
            Wrap(spacing: 8, children: [
              OutlinedButton.icon(
                onPressed: () async {
                  await Clipboard.setData(ClipboardData(text: d.listText));
                  if (context.mounted) {
                    ScaffoldMessenger.of(context)
                        .showSnackBar(const SnackBar(content: Text('Liste copiée.')));
                  }
                },
                icon: const Icon(Icons.copy, size: 18),
                label: const Text('Copier'),
              ),
              OutlinedButton.icon(
                onPressed: d.cards.isEmpty ? null : () => _createDeck(context, d),
                icon: const Icon(Icons.add, size: 18),
                label: const Text('Créer ce deck'),
              ),
            ]),
          ],
        ],
      ),
    );
  }
}

class _UserBubble extends StatelessWidget {
  const _UserBubble(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Align(
        alignment: Alignment.centerRight,
        child: Container(
          constraints: const BoxConstraints(maxWidth: 560),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            color: AppTheme.gold.withValues(alpha: 0.18),
            borderRadius: BorderRadius.circular(14),
          ),
          child: Text(text),
        ),
      );
}

