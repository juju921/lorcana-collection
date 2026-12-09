import 'package:material_ui/material_ui.dart';

import '../app_scope.dart';
import '../models/card_filter.dart';
import '../models/deck.dart';
import '../models/lorcana_card.dart';
import '../widgets/card_grid_tile.dart';
import '../widgets/filter_panel.dart';

/// Les filtres actifs, visibles et retirables d'un clic.
class _ActiveFilters extends StatelessWidget {
  const _ActiveFilters(
      {required this.filter, required this.sets, required this.onChanged});

  final CardFilter filter;
  final List<LorcanaSet> sets;
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context) {
    String setName(String code) =>
        sets.firstWhere((s) => s.code == code,
            orElse: () => LorcanaSet(code: code, name: 'Set $code')).name;
    final chips = <(String, VoidCallback)>[
      if (filter.owned == OwnedFilter.owned)
        ('Possédées', () => filter.owned = OwnedFilter.all),
      if (filter.owned == OwnedFilter.missing)
        ('Manquantes', () => filter.owned = OwnedFilter.all),
      for (final c in filter.sets) (setName(c), () => filter.sets.remove(c)),
      for (final i in filter.inks)
        (inkLabels[i] ?? i, () => filter.inks.remove(i)),
      for (final c in filter.costs.toList()..sort())
        ('Coût ${c == maxCostBucket ? '$c+' : c}', () => filter.costs.remove(c)),
      for (final r in filter.rarities)
        (prettyLabel(r), () => filter.rarities.remove(r)),
      for (final t in filter.types)
        (prettyLabel(t), () => filter.types.remove(t)),
      if (filter.inkwell != null)
        (filter.inkwell! ? 'Avec encrier' : 'Sans encrier',
            () => filter.inkwell = null),
    ];
    return SizedBox(
      height: 48,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
        children: [
          for (final (label, remove) in chips)
            Padding(
              padding: const EdgeInsets.only(right: 6),
              child: InputChip(
                label: Text(label),
                onDeleted: () {
                  remove();
                  onChanged();
                },
                deleteButtonTooltipMessage: 'Retirer ce filtre',
              ),
            ),
          TextButton(
            onPressed: () {
              filter.reset();
              onChanged();
            },
            child: const Text('Tout effacer'),
          ),
        ],
      ),
    );
  }
}

/// Toutes les cartes, avec recherche, filtres, choix du set et tri.
class CatalogScreen extends StatefulWidget {
  const CatalogScreen({super.key, this.deckId});

  /// En mode ajout au deck : les tuiles ont des boutons + / −.
  final String? deckId;

  @override
  State<CatalogScreen> createState() => _CatalogScreenState();
}

class _CatalogScreenState extends State<CatalogScreen> {
  final _filter = CardFilter();
  List<LorcanaCard>? _cards;
  FormatRules? _rules;
  bool _legalOnly = true;
  List<LorcanaSet> _sets = [];
  String? _error;
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_started) {
      _started = true;
      _load();
    }
  }

  Future<void> _load() async {
    final api = AppScope.of(context).api;
    setState(() => _error = null);
    try {
      final results = await Future.wait([api.allCards(), api.sets()]);
      if (!mounted) return;
      setState(() {
        _cards = results[0] as List<LorcanaCard>;
        _rules = FormatRules(_cards!);
        _sets = results[1] as List<LorcanaSet>;
      });
    } catch (e) {
      if (mounted) setState(() => _error = 'Impossible de charger les cartes : $e');
    }
  }

  void _changed() => setState(() {});

  Widget _panel() => FilterPanel(
        filter: _filter,
        sets: _sets,
        cards: _cards ?? const [],
        onChanged: _changed,
      );

  void _openFilters() {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (context) => StatefulBuilder(
        builder: (context, setSheetState) => SizedBox(
          height: MediaQuery.sizeOf(context).height * 0.8,
          child: FilterPanel(
            filter: _filter,
            sets: _sets,
            cards: _cards ?? const [],
            onChanged: () {
              setSheetState(() {});
              _changed();
            },
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final scope = AppScope.of(context);
    final wide = MediaQuery.sizeOf(context).width >= 1000;
    final deck =
        widget.deckId == null ? null : scope.decks.byId(widget.deckId!);
    final rules = _rules;
    _filter.extra = deck != null && _legalOnly && rules != null
        ? (c) => rules.isLegal(c, deck.format)
        : null;

    if (_error != null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Catalogue')),
        body: Center(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Text(_error!),
            const SizedBox(height: 12),
            FilledButton(onPressed: _load, child: const Text('Réessayer')),
          ]),
        ),
      );
    }

    final body = ListenableBuilder(
      listenable: Listenable.merge([scope.prices, scope.collection, scope.decks]),
      builder: (context, _) {
        final cards = _cards;
        if (cards == null) {
          return const Center(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              CircularProgressIndicator(),
              SizedBox(height: 12),
              Text('Chargement de toutes les cartes…'),
            ]),
          );
        }
        final shown = _filter.apply(
          cards,
          priceOf: (id) => scope.prices.priceOf(id)?.trend,
          quantityOf: scope.collection.quantityOf,
        );
        return Column(children: [
          _Toolbar(
            filter: _filter,
            sets: _sets,
            count: shown.length,
            showFilterButton: !wide,
            onFilters: _openFilters,
            onChanged: _changed,
          ),
          if (_filter.activeCount > 0)
            _ActiveFilters(filter: _filter, sets: _sets, onChanged: _changed),
          Expanded(
            child: shown.isEmpty
                ? Center(
                    child: Column(mainAxisSize: MainAxisSize.min, children: [
                      const Icon(Icons.search_off, size: 40),
                      const SizedBox(height: 8),
                      const Text('Aucune carte ne correspond à ces critères.'),
                      const SizedBox(height: 12),
                      if (_filter.activeCount > 0)
                        OutlinedButton(
                          onPressed: () {
                            _filter.reset();
                            _changed();
                          },
                          child: const Text('Effacer les filtres'),
                        ),
                    ]),
                  )
                : GridView.builder(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                    gridDelegate: cardGridDelegate(deckMode: deck != null),
                    itemCount: shown.length,
                    itemBuilder: (_, i) =>
                        CardGridTile(card: shown[i], deck: deck),
                  ),
          ),
        ]);
      },
    );

    final appBar = deck == null
        ? AppBar(title: const Text('Catalogue'))
        : AppBar(
            title: ListenableBuilder(
              listenable: scope.decks,
              builder: (context, _) =>
                  Text('${deck.name} · ${deck.size}/$deckMinCards'),
            ),
            actions: [
              Padding(
                padding: const EdgeInsets.only(right: 12),
                child: FilterChip(
                  label: Text('Autorisées en ${deck.format.label.split(' ').first}'),
                  selected: _legalOnly,
                  onSelected: (v) => setState(() => _legalOnly = v),
                ),
              ),
            ],
          );
    return Scaffold(
      appBar: appBar,
      body: wide
          ? Row(children: [
              SizedBox(width: 300, child: _panel()),
              const VerticalDivider(width: 1),
              Expanded(child: body),
            ])
          : body,
    );
  }
}

class _Toolbar extends StatefulWidget {
  const _Toolbar({
    required this.filter,
    required this.sets,
    required this.count,
    required this.showFilterButton,
    required this.onFilters,
    required this.onChanged,
  });

  final CardFilter filter;
  final List<LorcanaSet> sets;
  final int count;
  final bool showFilterButton;
  final VoidCallback onFilters;
  final VoidCallback onChanged;

  @override
  State<_Toolbar> createState() => _ToolbarState();
}

class _ToolbarState extends State<_Toolbar> {
  late final _search = TextEditingController(text: widget.filter.query);

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final filter = widget.filter;
    final sets = widget.sets;
    final count = widget.count;
    final onChanged = widget.onChanged;
    final selectedSet = filter.sets.length == 1 ? filter.sets.first : null;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 0),
      child: Wrap(
        spacing: 12,
        runSpacing: 8,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          SizedBox(
            width: 300,
            child: TextField(
              controller: _search,
              decoration: InputDecoration(
                prefixIcon: const Icon(Icons.search),
                hintText: 'Nom, texte ou classification',
                suffixIcon: filter.query.isEmpty
                    ? null
                    : IconButton(
                        tooltip: 'Effacer la recherche',
                        icon: const Icon(Icons.close),
                        onPressed: () {
                          _search.clear();
                          filter.query = '';
                          onChanged();
                        },
                      ),
              ),
              onChanged: (v) {
                filter.query = v;
                onChanged();
              },
            ),
          ),
          // Choix rapide d'un set.
          DropdownButton<String?>(
            value: selectedSet,
            hint: Text(filter.sets.length > 1
                ? '${filter.sets.length} sets'
                : 'Tous les sets'),
            items: [
              const DropdownMenuItem(value: null, child: Text('Tous les sets')),
              for (final s in sets)
                DropdownMenuItem(value: s.code, child: Text(s.name)),
            ],
            onChanged: (code) {
              filter.sets
                ..clear()
                ..addAll([?code]);
              onChanged();
            },
          ),
          DropdownButton<CardSort>(
            value: filter.sort,
            items: [
              for (final s in CardSort.values)
                DropdownMenuItem(value: s, child: Text(s.label)),
            ],
            onChanged: (s) {
              filter.sort = s!;
              onChanged();
            },
          ),
          if (widget.showFilterButton)
            Badge(
              isLabelVisible: filter.activeCount > 0,
              label: Text('${filter.activeCount}'),
              child: OutlinedButton.icon(
                icon: const Icon(Icons.tune),
                label: const Text('Filtres'),
                onPressed: widget.onFilters,
              ),
            ),
          Text('$count carte${count > 1 ? 's' : ''}'),
        ],
      ),
    );
  }
}
