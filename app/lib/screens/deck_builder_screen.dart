import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../app_scope.dart';
import '../format.dart';
import '../models/card_filter.dart';
import '../models/deck.dart';
import '../models/lorcana_card.dart';
import '../widgets/card_grid_tile.dart';
import '../widgets/card_image.dart';
import '../widgets/catalog_toolbar.dart';
import '../widgets/deck_panel.dart';
import '../widgets/filter_panel.dart';
import 'card_detail_screen.dart';
import 'deck_screen.dart';

/// Construction d'un deck : le catalogue et le deck sont visibles en même
/// temps. Toucher une carte l'ajoute ; le bouton − la retire.
class DeckBuilderScreen extends StatefulWidget {
  const DeckBuilderScreen({super.key, required this.deckId, this.initialInks});

  final String deckId;
  final Set<String>? initialInks;

  @override
  State<DeckBuilderScreen> createState() => _DeckBuilderScreenState();
}

class _DeckBuilderScreenState extends State<DeckBuilderScreen> {
  static const _hintKey = 'deck_builder_hint_seen';

  final _filter = CardFilter();
  List<LorcanaCard>? _cards;
  List<LorcanaSet> _sets = [];
  FormatRules? _rules;
  bool _legalOnly = true;
  bool _showHint = false;
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    _load();
    SharedPreferences.getInstance().then((p) {
      if (mounted && !(p.getBool(_hintKey) ?? false)) {
        setState(() => _showHint = true);
      }
    });
  }

  Future<void> _load() async {
    final scope = AppScope.of(context);
    final results = await scope.api.allCards().then((c) async => [c, await scope.api.sets()]);
    if (!mounted) return;
    final cards = results[0] as List<LorcanaCard>;
    final byId = {for (final c in cards) c.id: c};
    final deck = scope.decks.byId(widget.deckId);
    // Filtre d'encres : celles choisies à la création, sinon celles du deck.
    final inks = widget.initialInks ??
        {
          for (final id in deck?.cards.keys ?? const <String>[])
            ...?byId[id]?.allInks,
        };
    setState(() {
      _cards = cards;
      _sets = results[1] as List<LorcanaSet>;
      _rules = FormatRules(cards);
      if (inks.length <= deckMaxInks) _filter.inks.addAll(inks);
    });
  }

  void _dismissHint() {
    setState(() => _showHint = false);
    SharedPreferences.getInstance().then((p) => p.setBool(_hintKey, true));
  }

  void _openDetails() => Navigator.of(context).push(MaterialPageRoute(
        builder: (_) => DeckScreen(deckId: widget.deckId),
      ));

  void _openDeckSheet(Deck deck, Map<String, LorcanaCard> byId) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (context) => SizedBox(
        height: MediaQuery.sizeOf(context).height * 0.75,
        child: ListenableBuilder(
          listenable: Listenable.merge(
              [AppScope.of(context).decks, AppScope.of(context).prices]),
          builder: (context, _) => DeckPanel(
            deck: deck,
            byId: byId,
            rules: _rules!,
            onOpenDetails: () {
              Navigator.pop(context);
              _openDetails();
            },
          ),
        ),
      ),
    );
  }

  void _openFilters() {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (context) => StatefulBuilder(
        builder: (context, setSheet) => SizedBox(
          height: MediaQuery.sizeOf(context).height * 0.8,
          child: FilterPanel(
            filter: _filter,
            sets: _sets,
            cards: _cards ?? const [],
            onChanged: () {
              setSheet(() {});
              setState(() {});
            },
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final scope = AppScope.of(context);
    final width = MediaQuery.sizeOf(context).width;
    final threeColumns = width >= 1200;
    final twoColumns = width >= 840;

    return ListenableBuilder(
      listenable: Listenable.merge([scope.decks, scope.prices, scope.collection]),
      builder: (context, _) {
        final deck = scope.decks.byId(widget.deckId);
        final cards = _cards;
        final rules = _rules;
        if (deck == null) {
          return Scaffold(appBar: AppBar(), body: const Center(child: Text('Deck introuvable')));
        }
        if (cards == null || rules == null) {
          return Scaffold(
            appBar: AppBar(title: Text(deck.name)),
            body: const Center(child: CircularProgressIndicator()),
          );
        }
        final byId = {for (final c in cards) c.id: c};
        _filter.extra = _legalOnly ? (c) => rules.isLegal(c, deck.format) : null;
        final shown = _filter.apply(
          cards,
          priceOf: (id) => scope.prices.priceOf(id)?.trend,
          quantityOf: scope.collection.quantityOf,
        );

        // Exemplaires déjà dans le deck par nom complet (toutes impressions).
        final copiesByName = <String, int>{};
        for (final e in deck.cards.entries) {
          final c = byId[e.key];
          if (c != null) copiesByName[c.fullName] = (copiesByName[c.fullName] ?? 0) + e.value;
        }

        void add(LorcanaCard card) {
          if ((copiesByName[card.fullName] ?? 0) >= deckMaxCopies) {
            ScaffoldMessenger.of(context)
              ..hideCurrentSnackBar()
              ..showSnackBar(SnackBar(
                content: Text('Maximum $deckMaxCopies exemplaires de ${card.fullName}.'),
                duration: const Duration(seconds: 2),
              ));
            return;
          }
          HapticFeedback.selectionClick();
          scope.decks.setQuantity(deck, card.id, (deck.cards[card.id] ?? 0) + 1);
        }

        final catalog = Column(children: [
          if (_showHint)
            Card(
              margin: const EdgeInsets.fromLTRB(16, 8, 16, 4),
              child: ListTile(
                leading: const Icon(Icons.touch_app_outlined),
                title: const Text('Touche une carte pour l\'ajouter au deck.'),
                subtitle: const Text(
                    'Le bouton − la retire, et ⓘ ouvre sa fiche. Ton deck se met à jour en direct.'),
                trailing: IconButton(
                  tooltip: "Fermer l'aide",
                  icon: const Icon(Icons.close),
                  onPressed: _dismissHint,
                ),
              ),
            ),
          CatalogToolbar(
            filter: _filter,
            sets: _sets,
            count: shown.length,
            showFilterButton: !threeColumns,
            onFilters: _openFilters,
            onChanged: () => setState(() {}),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
            child: Align(
              alignment: Alignment.centerLeft,
              child: FilterChip(
                label: Text('Autorisées en ${deck.format.label.split(' ').first}'),
                selected: _legalOnly,
                onSelected: (v) => setState(() => _legalOnly = v),
              ),
            ),
          ),
          if (_filter.activeCount > 0)
            ActiveFilters(filter: _filter, sets: _sets, onChanged: () => setState(() {})),
          Expanded(
            child: shown.isEmpty
                ? const Center(child: Text('Aucune carte ne correspond à ces critères.'))
                : GridView.builder(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                    gridDelegate: cardGridDelegate(aspectRatio: 0.55),
                    itemCount: shown.length,
                    itemBuilder: (_, i) {
                      final card = shown[i];
                      return _BuilderTile(
                        card: card,
                        quantity: deck.cards[card.id] ?? 0,
                        full: (copiesByName[card.fullName] ?? 0) >= deckMaxCopies,
                        price: scope.prices.priceOf(card.id)?.trend,
                        onAdd: () => add(card),
                        onRemove: () => scope.decks
                            .setQuantity(deck, card.id, (deck.cards[card.id] ?? 0) - 1),
                        onInfo: () => Navigator.of(context).push(MaterialPageRoute(
                          builder: (_) => CardDetailScreen(card: card),
                        )),
                      );
                    },
                  ),
          ),
        ]);

        final panel = DeckPanel(
          deck: deck,
          byId: byId,
          rules: rules,
          onOpenDetails: _openDetails,
        );

        final check = DeckCheck.of(deck, byId, rules);
        return Scaffold(
          appBar: AppBar(title: Text(deck.name)),
          body: twoColumns
              ? Row(children: [
                  if (threeColumns) ...[
                    SizedBox(
                      width: 280,
                      child: FilterPanel(
                        filter: _filter,
                        sets: _sets,
                        cards: cards,
                        onChanged: () => setState(() {}),
                      ),
                    ),
                    const VerticalDivider(width: 1),
                  ],
                  Expanded(child: catalog),
                  const VerticalDivider(width: 1),
                  SizedBox(width: 340, child: panel),
                ])
              : catalog,
          // Sur mobile : barre du deck toujours visible.
          bottomNavigationBar: twoColumns
              ? null
              : Material(
                  elevation: 8,
                  color: Theme.of(context).colorScheme.surfaceContainerHigh,
                  child: SafeArea(
                    top: false,
                    child: InkWell(
                      onTap: () => _openDeckSheet(deck, byId),
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(16, 10, 12, 10),
                        child: Row(children: [
                          for (final ink in check.inks)
                            Padding(
                              padding: const EdgeInsets.only(right: 4),
                              child: CircleAvatar(radius: 7, backgroundColor: inkColors[ink]),
                            ),
                          const SizedBox(width: 4),
                          Expanded(
                            child: Text(
                              '${check.size} / $deckMinCards cartes · ${euros(_value(deck, scope))}',
                              style: Theme.of(context).textTheme.titleSmall,
                            ),
                          ),
                          FilledButton.tonalIcon(
                            onPressed: () => _openDeckSheet(deck, byId),
                            icon: const Icon(Icons.layers),
                            label: const Text('Voir le deck'),
                          ),
                        ]),
                      ),
                    ),
                  ),
                ),
        );
      },
    );
  }

  double _value(Deck deck, AppScope scope) {
    var v = 0.0;
    for (final e in deck.cards.entries) {
      v += (scope.prices.priceOf(e.key)?.trend ?? 0) * e.value;
    }
    return v;
  }
}

class _BuilderTile extends StatelessWidget {
  const _BuilderTile({
    required this.card,
    required this.quantity,
    required this.full,
    required this.price,
    required this.onAdd,
    required this.onRemove,
    required this.onInfo,
  });

  final LorcanaCard card;
  final int quantity;
  final bool full;
  final double? price;
  final VoidCallback onAdd;
  final VoidCallback onRemove;
  final VoidCallback onInfo;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Semantics(
      button: true,
      label: 'Ajouter ${card.fullName} au deck, $quantity dans le deck',
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Stack(children: [
          InkWell(
            borderRadius: BorderRadius.circular(8),
            onTap: onAdd,
            child: AnimatedOpacity(
              duration: const Duration(milliseconds: 150),
              opacity: full ? 0.5 : 1,
              child: Container(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: quantity > 0 ? scheme.primary : Colors.transparent,
                    width: 3,
                  ),
                ),
                child: CardImage(url: card.imageSmall),
              ),
            ),
          ),
          Positioned(
            top: 4,
            left: 4,
            child: _RoundButton(icon: Icons.info_outline, tooltip: 'Voir la fiche', onTap: onInfo),
          ),
          if (quantity > 0) ...[
            Positioned(
              top: 6,
              right: 6,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: scheme.primary,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Text('×$quantity',
                    style: TextStyle(
                        color: scheme.onPrimary, fontWeight: FontWeight.bold, fontSize: 16)),
              ),
            ),
            Positioned(
              bottom: 6,
              right: 6,
              child: _RoundButton(icon: Icons.remove, tooltip: 'Retirer du deck', onTap: onRemove),
            ),
          ],
          if (full)
            const Positioned.fill(
              child: Center(
                child: Chip(label: Text('Max 4')),
              ),
            ),
        ]),
        const SizedBox(height: 4),
        Text(card.fullName,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.labelLarge),
        Row(children: [
          for (final ink in card.allInks)
            Padding(
              padding: const EdgeInsets.only(right: 4),
              child: CircleAvatar(radius: 5, backgroundColor: inkColors[ink]),
            ),
          if (card.cost != null) Text('Coût ${card.cost}', style: Theme.of(context).textTheme.labelSmall),
          const Spacer(),
          Text(euros(price), style: Theme.of(context).textTheme.labelMedium),
        ]),
      ]),
    );
  }
}

class _RoundButton extends StatelessWidget {
  const _RoundButton({required this.icon, required this.tooltip, required this.onTap});

  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Material(
        color: Colors.black.withValues(alpha: 0.6),
        shape: const CircleBorder(),
        child: IconButton(
          tooltip: tooltip,
          icon: Icon(icon, color: Colors.white, size: 20),
          onPressed: onTap,
          constraints: const BoxConstraints(minWidth: 40, minHeight: 40),
        ),
      );
}
