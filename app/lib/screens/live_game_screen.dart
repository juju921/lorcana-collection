import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../app_scope.dart';
import '../models/coach.dart';
import '../models/deck.dart';
import '../models/lorcana_card.dart';
import '../theme.dart';
import '../widgets/coach_widgets.dart';
import 'home_shell.dart';

/// Une carte en jeu : la mienne (id de carte) ou celle de l'adversaire.
class _InPlay {
  _InPlay(this.card);
  final LorcanaCard card;
  bool exerted = false;
  int damage = 0;

  Map<String, Object> toJson() => {
        'name': card.fullName,
        if (exerted) 'exerted': true,
        if (damage > 0) 'damage': damage,
      };
}

/// Partie en direct : le joueur note sa main et le plateau à chaque tour,
/// le coach lui dit quoi jouer et pourquoi.
class LiveGameScreen extends StatefulWidget {
  const LiveGameScreen({super.key, required this.deckId, this.opponent});

  final String deckId;
  final String? opponent;

  @override
  State<LiveGameScreen> createState() => _LiveGameScreenState();
}

class _LiveGameScreenState extends State<LiveGameScreen> {
  Future<List<LorcanaCard>>? _cards;
  List<LorcanaCard> _all = const [];
  Map<String, LorcanaCard> _byId = const {};

  String? _opponent;
  bool _first = true;
  int _turn = 0; // 0 : main de départ
  int _myLore = 0, _oppLore = 0, _ink = 0, _oppInk = 0;
  final _hand = <LorcanaCard>[];
  final _myBoard = <_InPlay>[];
  final _oppBoard = <_InPlay>[];
  final _notes = TextEditingController();

  CoachAnswer? _advice;
  final _history = <({bool fromUser, String text})>[];
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _opponent = widget.opponent;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _cards ??= AppScope.of(context).api.allCards().then((all) {
      if (mounted) {
        setState(() {
          _all = all;
          _byId = {for (final c in all) c.id: c};
        });
      }
      return all;
    });
  }

  @override
  void dispose() {
    _notes.dispose();
    super.dispose();
  }

  Deck? get _deck => AppScope.of(context).decks.byId(widget.deckId);

  /// Exemplaires encore dans la pioche (deck moins main et plateau).
  Map<LorcanaCard, int> _library(Deck deck) {
    final used = <String, int>{};
    for (final c in [..._hand, for (final p in _myBoard) p.card]) {
      used[c.id] = (used[c.id] ?? 0) + 1;
    }
    final library = <LorcanaCard, int>{};
    for (final e in deck.cards.entries) {
      final c = _byId[e.key];
      if (c != null) library[c] = e.value - (used[e.key] ?? 0);
    }
    return library;
  }

  void _drawOpeningHand(Deck deck) {
    setState(() {
      _hand
        ..clear()
        ..addAll(drawHand(deck.cards, 7, Random()).map((id) => _byId[id]).whereType<LorcanaCard>());
      _advice = null;
    });
  }

  Future<void> _pickFromDeck(Deck deck) async {
    final lib = _library(deck);
    final entries = lib.entries.toList()
      ..sort((a, b) {
        final d = (a.key.cost ?? 0) - (b.key.cost ?? 0);
        return d != 0 ? d : a.key.fullName.compareTo(b.key.fullName);
      });
    final picked = await showModalBottomSheet<LorcanaCard>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (context) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.7,
        builder: (context, controller) => ListView(
          controller: controller,
          children: [
            const Padding(
              padding: EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: Text('Ajouter une carte à ma main'),
            ),
            for (final e in entries)
              ListTile(
                enabled: e.value > 0,
                leading: CostBadge(e.key),
                title: Text(e.key.fullName),
                trailing: Text('×${e.value}'),
                onTap: () => Navigator.pop(context, e.key),
              ),
          ],
        ),
      ),
    );
    if (picked != null) setState(() => _hand.add(picked));
  }

  Future<void> _addOpponentCard() async {
    final picked = await showModalBottomSheet<LorcanaCard>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (context) => _CardSearchSheet(all: _all),
    );
    if (picked != null) setState(() => _oppBoard.add(_InPlay(picked)));
  }

  Future<void> _handCardMenu(LorcanaCard card) async {
    final action = await showModalBottomSheet<String>(
      context: context,
      builder: (context) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          ListTile(title: Text(card.fullName), subtitle: Text(card.text ?? '', maxLines: 3, overflow: TextOverflow.ellipsis)),
          ListTile(
            leading: const Icon(Icons.play_arrow),
            title: Text(card.types.contains('Action') ? 'Jouer (puis défausser)' : 'Jouer sur le plateau'),
            onTap: () => Navigator.pop(context, 'play'),
          ),
          if (card.inkwell)
            ListTile(
              leading: const Icon(Icons.water_drop_outlined),
              title: const Text("Mettre dans l'encrier"),
              onTap: () => Navigator.pop(context, 'ink'),
            ),
          ListTile(
            leading: const Icon(Icons.delete_outline),
            title: const Text('Retirer de la main'),
            onTap: () => Navigator.pop(context, 'remove'),
          ),
        ]),
      ),
    );
    if (action == null) return;
    setState(() {
      _hand.remove(card);
      if (action == 'play' && !card.types.contains('Action')) _myBoard.add(_InPlay(card));
      if (action == 'ink') _ink++;
    });
  }

  void _nextTurn() {
    setState(() {
      if (_advice != null) {
        _history.add((fromUser: true, text: _stateSummary()));
        _history.add((fromUser: false, text: _advice!.asHistory));
      }
      _turn++;
      for (final p in _myBoard) {
        p.exerted = false;
      }
      _advice = null;
      _error = null;
    });
  }

  String _stateSummary() =>
      'Tour $_turn : main ${_hand.map((c) => c.fullName).join(', ')} ; plateau ${_myBoard.map((p) => p.card.fullName).join(', ')} ; '
      'adversaire ${_oppBoard.map((p) => p.card.fullName).join(', ')} ; lore $_myLore-$_oppLore ; encre $_ink.';

  Future<void> _askCoach(Deck deck) async {
    final scope = AppScope.of(context);
    final client = scope.account.client;
    if (client == null || !scope.account.signedIn) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final answer = await scope.coach.call(
        client: client,
        mode: 'live',
        deck: deck,
        byId: _byId,
        opponent: _opponent,
        history: _history.length > 6 ? _history.sublist(_history.length - 6) : _history,
        extra: {
          'live': {
            'turn': _turn,
            'first': _first,
            'myLore': _myLore,
            'oppLore': _oppLore,
            'ink': _ink,
            'oppInk': _oppInk,
            'hand': [for (final c in _hand) c.fullName],
            'myBoard': [for (final p in _myBoard) p.toJson()],
            'oppBoard': [for (final p in _oppBoard) p.toJson()],
            if (_notes.text.trim().isNotEmpty) 'notes': _notes.text.trim(),
          },
        },
      );
      if (mounted) setState(() => _advice = CoachAnswer.fromJson(answer));
    } catch (e) {
      if (mounted) setState(() => _error = '$e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _newGame() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Nouvelle partie ?'),
        content: const Text('La main, le plateau et les scores repartent de zéro.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Annuler')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Recommencer')),
        ],
      ),
    );
    if (ok != true) return;
    setState(() {
      _turn = 0;
      _myLore = _oppLore = _ink = _oppInk = 0;
      _hand.clear();
      _myBoard.clear();
      _oppBoard.clear();
      _history.clear();
      _notes.clear();
      _advice = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final scope = AppScope.of(context);
    final deck = _deck;
    final theme = Theme.of(context);
    if (deck == null) {
      return Scaffold(appBar: AppBar(), body: const Center(child: Text('Deck introuvable')));
    }
    final opponents = [for (final a in scope.coach.meta?.archetypes ?? const <Archetype>[]) a.name];
    if (_opponent != null && _opponent!.isNotEmpty && !opponents.contains(_opponent)) {
      opponents.insert(0, _opponent!);
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(_turn == 0 ? 'Partie en direct · main de départ' : 'Partie en direct · tour $_turn'),
        actions: [
          IconButton(tooltip: 'Nouvelle partie', icon: const Icon(Icons.restart_alt), onPressed: _newGame),
        ],
      ),
      body: _all.isEmpty
          ? const Center(child: CircularProgressIndicator())
          : Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 900),
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
                  children: [
                    if (_turn == 0) ...[
                      Text(
                        "Note ta main de départ, ou tire 7 cartes au hasard pour t'entraîner. "
                        'Le coach te dira quoi garder, puis à chaque tour quoi jouer et pourquoi.',
                        style: theme.textTheme.bodyMedium,
                      ),
                      const SizedBox(height: 12),
                      DropdownButtonFormField<String>(
                        initialValue: _opponent ?? '',
                        isExpanded: true,
                        decoration: const InputDecoration(labelText: 'Adversaire', border: OutlineInputBorder()),
                        items: [
                          const DropdownMenuItem(value: '', child: Text('Inconnu')),
                          for (final o in opponents)
                            DropdownMenuItem(value: o, child: Text(o, overflow: TextOverflow.ellipsis)),
                        ],
                        onChanged: (v) => setState(() => _opponent = v),
                      ),
                      const SizedBox(height: 12),
                      SegmentedButton<bool>(
                        segments: const [
                          ButtonSegment(value: true, label: Text('Je commence')),
                          ButtonSegment(value: false, label: Text('Je joue second')),
                        ],
                        selected: {_first},
                        onSelectionChanged: (s) => setState(() => _first = s.first),
                      ),
                      const SizedBox(height: 12),
                    ] else
                      _Scores(
                        myLore: _myLore,
                        oppLore: _oppLore,
                        ink: _ink,
                        oppInk: _oppInk,
                        onMyLore: (v) => setState(() => _myLore = v.clamp(0, 99)),
                        onOppLore: (v) => setState(() => _oppLore = v.clamp(0, 99)),
                        onInk: (v) => setState(() => _ink = v.clamp(0, 60)),
                        onOppInk: (v) => setState(() => _oppInk = v.clamp(0, 60)),
                      ),
                    _Zone(
                      title: 'Ma main (${_hand.length})',
                      actions: [
                        if (_turn == 0)
                          TextButton.icon(
                            onPressed: () => _drawOpeningHand(deck),
                            icon: const Icon(Icons.shuffle, size: 18),
                            label: const Text('Tirer 7 cartes'),
                          ),
                        TextButton.icon(
                          onPressed: () => _pickFromDeck(deck),
                          icon: const Icon(Icons.add, size: 18),
                          label: Text(_turn == 0 ? 'Ajouter' : 'Piocher'),
                        ),
                      ],
                      empty: 'Aucune carte',
                      children: [
                        for (final c in _hand)
                          _CardChip(card: c, onTap: () => _handCardMenu(c)),
                      ],
                    ),
                    if (_turn > 0) ...[
                      _Zone(
                        title: 'Mon plateau',
                        empty: 'Rien en jeu. Touche une carte de ta main pour la jouer.',
                        children: [
                          for (final p in _myBoard)
                            _BoardChip(
                              item: p,
                              onChanged: () => setState(() {}),
                              onRemove: () => setState(() => _myBoard.remove(p)),
                            ),
                        ],
                      ),
                      _Zone(
                        title: 'Plateau adverse',
                        actions: [
                          TextButton.icon(
                            onPressed: _addOpponentCard,
                            icon: const Icon(Icons.add, size: 18),
                            label: const Text('Ajouter'),
                          ),
                        ],
                        empty: 'Rien en jeu',
                        children: [
                          for (final p in _oppBoard)
                            _BoardChip(
                              item: p,
                              onChanged: () => setState(() {}),
                              onRemove: () => setState(() => _oppBoard.remove(p)),
                            ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      TextField(
                        controller: _notes,
                        minLines: 1,
                        maxLines: 3,
                        decoration: const InputDecoration(
                          border: OutlineInputBorder(),
                          labelText: 'Remarques (facultatif)',
                          hintText: "ex. il lui reste 2 cartes en main, il a joué Be Prepared au tour d'avant",
                        ),
                      ),
                    ],
                    const SizedBox(height: 16),
                    if (_error != null) ...[
                      Text(_error!, style: TextStyle(color: theme.colorScheme.error)),
                      const SizedBox(height: 8),
                    ],
                    if (!scope.account.signedIn)
                      OutlinedButton.icon(
                        onPressed: () => openAccount(context),
                        icon: const Icon(Icons.login),
                        label: const Text('Connecte-toi pour utiliser le coach'),
                      )
                    else
                      Row(children: [
                        Expanded(
                          child: FilledButton.icon(
                            onPressed: _busy || (_turn == 0 && _hand.isEmpty) ? null : () => _askCoach(deck),
                            icon: _busy
                                ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                                : const Icon(Icons.auto_awesome),
                            label: Text(_turn == 0 ? 'Que garder ?' : 'Que jouer ce tour ?'),
                          ),
                        ),
                        const SizedBox(width: 8),
                        OutlinedButton.icon(
                          onPressed: _busy ? null : _nextTurn,
                          icon: const Icon(Icons.skip_next),
                          label: Text(_turn == 0 ? 'Commencer' : 'Tour suivant'),
                        ),
                      ]),
                    if (scope.coach.remaining != null) ...[
                      const SizedBox(height: 6),
                      Text('${scope.coach.remaining} question(s) restante(s) aujourd\'hui',
                          style: theme.textTheme.bodySmall, textAlign: TextAlign.center),
                    ],
                    if (_advice != null) ...[
                      const SizedBox(height: 16),
                      CoachAnswerCard(answer: _advice!, deckId: null, cards: _cards),
                    ],
                  ],
                ),
              ),
            ),
    );
  }
}

class _Scores extends StatelessWidget {
  const _Scores({
    required this.myLore,
    required this.oppLore,
    required this.ink,
    required this.oppInk,
    required this.onMyLore,
    required this.onOppLore,
    required this.onInk,
    required this.onOppInk,
  });

  final int myLore, oppLore, ink, oppInk;
  final ValueChanged<int> onMyLore, onOppLore, onInk, onOppInk;

  @override
  Widget build(BuildContext context) {
    Widget counter(String label, int value, ValueChanged<int> onChanged, {Color? color}) => Card(
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 4),
            child: Column(children: [
              Text(label, style: Theme.of(context).textTheme.labelMedium, maxLines: 1, softWrap: false),
              Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                IconButton(
                  visualDensity: VisualDensity.compact,
                  icon: const Icon(Icons.remove),
                  onPressed: () => onChanged(value - 1),
                ),
                Text('$value', style: Theme.of(context).textTheme.titleLarge?.copyWith(color: color)),
                IconButton(
                  visualDensity: VisualDensity.compact,
                  icon: const Icon(Icons.add),
                  onPressed: () => onChanged(value + 1),
                ),
              ]),
            ]),
          ),
        );
    return GridView.count(
      crossAxisCount: MediaQuery.sizeOf(context).width >= 720 ? 4 : 2,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      childAspectRatio: 2.2,
      children: [
        counter('Ma lore', myLore, onMyLore, color: AppTheme.gold),
        counter('Lore adverse', oppLore, onOppLore),
        counter('Mon encre', ink, onInk),
        counter('Encre adverse', oppInk, onOppInk),
      ],
    );
  }
}

class _Zone extends StatelessWidget {
  const _Zone({required this.title, required this.children, required this.empty, this.actions = const []});

  final String title;
  final List<Widget> children;
  final String empty;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) => Card(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 4, 8, 12),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Expanded(child: Text(title, style: Theme.of(context).textTheme.titleSmall)),
              ...actions,
            ]),
            if (children.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Text(empty, style: Theme.of(context).textTheme.bodySmall),
              )
            else
              Wrap(spacing: 6, runSpacing: 6, children: children),
          ]),
        ),
      );
}

class _CardChip extends StatelessWidget {
  const _CardChip({required this.card, required this.onTap});
  final LorcanaCard card;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => ActionChip(
        avatar: CostBadge(card),
        label: Text(card.fullName, overflow: TextOverflow.ellipsis),
        onPressed: onTap,
      );
}

class _BoardChip extends StatelessWidget {
  const _BoardChip({required this.item, required this.onChanged, required this.onRemove});
  final _InPlay item;
  final VoidCallback onChanged;
  final VoidCallback onRemove;

  Future<void> _menu(BuildContext context) async {
    final action = await showModalBottomSheet<String>(
      context: context,
      builder: (context) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          ListTile(
            title: Text(item.card.fullName),
            subtitle: Text(item.card.text ?? '', maxLines: 3, overflow: TextOverflow.ellipsis),
          ),
          ListTile(
            leading: Icon(item.exerted ? Icons.check_box_outlined : Icons.rotate_90_degrees_cw_outlined),
            title: Text(item.exerted ? 'Redresser' : 'Épuiser'),
            onTap: () => Navigator.pop(context, 'exert'),
          ),
          ListTile(leading: const Icon(Icons.add), title: const Text('+1 dégât'), onTap: () => Navigator.pop(context, 'dmg+')),
          if (item.damage > 0)
            ListTile(leading: const Icon(Icons.remove), title: const Text('-1 dégât'), onTap: () => Navigator.pop(context, 'dmg-')),
          ListTile(
            leading: const Icon(Icons.close),
            title: const Text('Banni ou retiré du jeu'),
            onTap: () => Navigator.pop(context, 'remove'),
          ),
        ]),
      ),
    );
    switch (action) {
      case 'exert':
        item.exerted = !item.exerted;
      case 'dmg+':
        item.damage++;
      case 'dmg-':
        item.damage--;
      case 'remove':
        onRemove();
        return;
      default:
        return;
    }
    onChanged();
  }

  @override
  Widget build(BuildContext context) => ActionChip(
        avatar: CostBadge(item.card),
        label: Text(
          [
            item.card.fullName,
            if (item.exerted) '(épuisé)',
            if (item.damage > 0) '(${item.damage} dég.)',
          ].join(' '),
          overflow: TextOverflow.ellipsis,
        ),
        backgroundColor: item.exerted ? Colors.white10 : null,
        onPressed: () => _menu(context),
      );
}

/// Recherche d'une carte par son nom (pour le plateau adverse).
class _CardSearchSheet extends StatefulWidget {
  const _CardSearchSheet({required this.all});
  final List<LorcanaCard> all;

  @override
  State<_CardSearchSheet> createState() => _CardSearchSheetState();
}

class _CardSearchSheetState extends State<_CardSearchSheet> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final q = _query.toLowerCase().trim();
    final seen = <String>{};
    final results = q.length < 2
        ? const <LorcanaCard>[]
        : [
            for (final c in widget.all)
              if ((c.fullName.toLowerCase().contains(q) || (c.fullNameFr?.toLowerCase().contains(q) ?? false)) &&
                  seen.add(c.fullName))
                c,
          ].take(40).toList();
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SizedBox(
        height: MediaQuery.sizeOf(context).height * 0.7,
        child: Column(children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: TextField(
              autofocus: true,
              decoration: const InputDecoration(
                prefixIcon: Icon(Icons.search),
                hintText: "Nom de la carte adverse (anglais ou français)",
                border: OutlineInputBorder(),
              ),
              onChanged: (v) => setState(() => _query = v),
            ),
          ),
          Expanded(
            child: ListView(children: [
              for (final c in results)
                ListTile(
                  leading: CostBadge(c),
                  title: Text(c.fullName),
                  subtitle: c.fullNameFr == null ? null : Text(c.fullNameFr!),
                  onTap: () => Navigator.pop(context, c),
                ),
            ]),
          ),
        ]),
      ),
    );
  }
}
