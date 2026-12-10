import 'package:material_ui/material_ui.dart';

import 'card_tags.dart' show rarityLabel;

import '../models/card_filter.dart';
import '../models/lorcana_card.dart';
import 'filter_panel.dart';

/// Les filtres actifs, visibles et retirables d'un clic.
class ActiveFilters extends StatelessWidget {
  const ActiveFilters({
    super.key,
    required this.filter,
    required this.sets,
    required this.onChanged,
  });

  final CardFilter filter;
  final List<LorcanaSet> sets;
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context) {
    String setName(String code) => sets
        .firstWhere(
          (s) => s.code == code,
          orElse: () => LorcanaSet(code: code, name: 'Set $code'),
        )
        .name;
    final chips = <(String, VoidCallback)>[
      if (filter.owned == OwnedFilter.owned)
        ('Possédées', () => filter.owned = OwnedFilter.all),
      if (filter.owned == OwnedFilter.missing)
        ('Manquantes', () => filter.owned = OwnedFilter.all),
      for (final c in filter.sets) (setName(c), () => filter.sets.remove(c)),
      for (final i in filter.inks)
        (inkLabels[i] ?? i, () => filter.inks.remove(i)),
      for (final c in filter.costs.toList()..sort())
        (
          'Coût ${c == maxCostBucket ? '$c+' : c}',
          () => filter.costs.remove(c),
        ),
      for (final r in filter.rarities)
        (rarityLabel(r), () => filter.rarities.remove(r)),
      for (final t in filter.types)
        (prettyLabel(t), () => filter.types.remove(t)),
      if (filter.inkwell != null)
        (
          filter.inkwell! ? 'Avec encrier' : 'Sans encrier',
          () => filter.inkwell = null,
        ),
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

/// Recherche, choix du set, tri, bouton filtres et nombre de résultats.
class CatalogToolbar extends StatefulWidget {
  const CatalogToolbar({
    super.key,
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
  State<CatalogToolbar> createState() => CatalogToolbarState();
}

class CatalogToolbarState extends State<CatalogToolbar> {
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
            hint: Text(
              filter.sets.length > 1
                  ? '${filter.sets.length} sets'
                  : 'Tous les sets',
            ),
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
          // Voir les cartes en version normale ou foil.
          SegmentedButton<bool>(
            showSelectedIcon: false,
            segments: const [
              ButtonSegment(value: false, label: Text('Normal')),
              ButtonSegment(
                value: true,
                icon: Icon(Icons.auto_awesome, size: 16),
                label: Text('Foil'),
              ),
            ],
            selected: {filter.foil},
            onSelectionChanged: (s) {
              filter.foil = s.first;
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
