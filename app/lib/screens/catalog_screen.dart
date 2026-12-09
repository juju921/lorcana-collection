import 'package:material_ui/material_ui.dart';

import '../app_scope.dart';
import '../models/card_filter.dart';
import '../models/lorcana_card.dart';
import '../widgets/card_grid_tile.dart';
import '../widgets/catalog_toolbar.dart';
import 'scan_screen.dart';
import '../widgets/filter_panel.dart';

/// Toutes les cartes, avec recherche, filtres, choix du set et tri.
class CatalogScreen extends StatefulWidget {
  const CatalogScreen({super.key, this.initialSet});

  /// Ouvre le catalogue déjà filtré sur ce set (depuis l'accueil).
  final LorcanaSet? initialSet;

  @override
  State<CatalogScreen> createState() => _CatalogScreenState();
}

class _CatalogScreenState extends State<CatalogScreen> {
  final _filter = CardFilter();
  List<LorcanaCard>? _cards;

  List<LorcanaSet> _sets = [];
  String? _error;
  bool _started = false;

  @override
  void initState() {
    super.initState();
    final set = widget.initialSet;
    if (set != null) _filter.sets.add(set.code);
  }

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
      final results = await api.allCards().then(
        (c) async => [c, await api.sets()],
      );
      if (!mounted) return;
      setState(() {
        _cards = results[0] as List<LorcanaCard>;
        _sets = results[1] as List<LorcanaSet>;
      });
    } catch (e) {
      if (mounted) {
        setState(() => _error = 'Impossible de charger les cartes : $e');
      }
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

    if (_error != null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Catalogue')),
        body: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(_error!),
              const SizedBox(height: 12),
              FilledButton(onPressed: _load, child: const Text('Réessayer')),
            ],
          ),
        ),
      );
    }

    final body = ListenableBuilder(
      listenable: Listenable.merge([scope.prices, scope.collection]),
      builder: (context, _) {
        final cards = _cards;
        if (cards == null) {
          return const Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                CircularProgressIndicator(),
                SizedBox(height: 12),
                Text('Chargement de toutes les cartes…'),
              ],
            ),
          );
        }
        final shown = _filter.apply(
          cards,
          priceOf: (id) =>
              scope.prices.priceOf(id)?.priceFor(foil: _filter.foil),
          quantityOf: scope.collection.quantityOf,
        );
        return Column(
          children: [
            CatalogToolbar(
              filter: _filter,
              sets: _sets,
              count: shown.length,
              showFilterButton: !wide,
              onFilters: _openFilters,
              onChanged: _changed,
            ),
            if (_filter.activeCount > 0)
              ActiveFilters(filter: _filter, sets: _sets, onChanged: _changed),
            Expanded(
              child: shown.isEmpty
                  ? Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.search_off, size: 40),
                          const SizedBox(height: 8),
                          const Text(
                            'Aucune carte ne correspond à ces critères.',
                          ),
                          const SizedBox(height: 12),
                          if (_filter.activeCount > 0)
                            OutlinedButton(
                              onPressed: () {
                                _filter.reset();
                                _changed();
                              },
                              child: const Text('Effacer les filtres'),
                            ),
                        ],
                      ),
                    )
                  : GridView.builder(
                      padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                      gridDelegate: cardGridDelegate(),
                      itemCount: shown.length,
                      itemBuilder: (_, i) =>
                          CardGridTile(card: shown[i], foil: _filter.foil),
                    ),
            ),
          ],
        );
      },
    );

    return Scaffold(
      appBar: AppBar(
        title: Text(widget.initialSet?.name ?? 'Catalogue'),
        actions: [
          IconButton(
            tooltip: 'Scanner des cartes',
            icon: const Icon(Icons.document_scanner_outlined),
            onPressed: () => Navigator.of(context)
                .push(MaterialPageRoute(builder: (_) => const ScanScreen())),
          ),
        ],
      ),
      body: wide
          ? Row(
              children: [
                SizedBox(width: 300, child: _panel()),
                const VerticalDivider(width: 1),
                Expanded(child: body),
              ],
            )
          : body,
    );
  }
}
