import 'package:material_ui/material_ui.dart';

import 'card_tags.dart' show rarityLabel;
import 'rarity_icon.dart';

import '../models/card_filter.dart';
import '../models/lorcana_card.dart';

const inkColors = {
  'Amber': Color(0xFFF4B223),
  'Amethyst': Color(0xFF8E4A9B),
  'Emerald': Color(0xFF2E9B4F),
  'Ruby': Color(0xFFD3243F),
  'Sapphire': Color(0xFF1A8FD0),
  'Steel': Color(0xFF9AA4B1),
};

const inkLabels = {
  'Amber': 'Ambre',
  'Amethyst': 'Améthyste',
  'Emerald': 'Émeraude',
  'Ruby': 'Rubis',
  'Sapphire': 'Saphir',
  'Steel': 'Acier',
};

/// Panneau de filtres : à gauche sur grand écran, en feuille sur mobile.
class FilterPanel extends StatelessWidget {
  const FilterPanel({
    super.key,
    required this.filter,
    required this.sets,
    required this.cards,
    required this.onChanged,
  });

  final CardFilter filter;
  final List<LorcanaSet> sets;
  final List<LorcanaCard> cards;
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context) {
    final rarities = {for (final c in cards) c.rarity}
      ..removeWhere((r) => r.isEmpty);
    final orderedRarities = rarities.toList()
      ..sort((a, b) {
        final ia = rarityOrder.indexOf(a), ib = rarityOrder.indexOf(b);
        return (ia < 0 ? 99 : ia) - (ib < 0 ? 99 : ib);
      });
    final types = ({for (final c in cards) ...c.types}.toList()..sort());

    void toggle<T>(Set<T> set, T value) {
      set.contains(value) ? set.remove(value) : set.add(value);
      onChanged();
    }

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Row(children: [
          Text('Filtres', style: Theme.of(context).textTheme.titleMedium),
          const Spacer(),
          TextButton(
            onPressed: filter.activeCount == 0
                ? null
                : () {
                    filter.reset();
                    onChanged();
                  },
            child: const Text('Réinitialiser'),
          ),
        ]),
        _Section('Ma collection', [
          for (final (value, label) in const [
            (OwnedFilter.all, 'Toutes'),
            (OwnedFilter.owned, 'Possédées'),
            (OwnedFilter.missing, 'Manquantes'),
          ])
            ChoiceChip(
              label: Text(label),
              selected: filter.owned == value,
              onSelected: (_) {
                filter.owned = value;
                onChanged();
              },
            ),
        ]),
        _Section('Encre', [
          for (final ink in inkColors.keys)
            FilterChip(
              avatar: CircleAvatar(backgroundColor: inkColors[ink], radius: 7),
              label: Text(inkLabels[ink]!),
              selected: filter.inks.contains(ink),
              onSelected: (_) => toggle(filter.inks, ink),
            ),
        ]),
        _Section("Coût d'encre", [
          for (var cost = 0; cost <= maxCostBucket; cost++)
            FilterChip(
              label: Text(cost == maxCostBucket ? '$cost+' : '$cost'),
              selected: filter.costs.contains(cost),
              onSelected: (_) => toggle(filter.costs, cost),
            ),
        ]),
        _Section('Rareté', [
          for (final r in orderedRarities)
            FilterChip(
              avatar: RarityIcon(r, size: 18),
              label: Text(rarityLabel(r)),
              selected: filter.rarities.contains(r),
              onSelected: (_) => toggle(filter.rarities, r),
            ),
        ]),
        _Section('Type', [
          for (final t in types)
            FilterChip(
              label: Text(prettyLabel(t)),
              selected: filter.types.contains(t),
              onSelected: (_) => toggle(filter.types, t),
            ),
        ]),
        _Section('Encrier', [
          for (final (value, label) in [(true, 'Avec encrier'), (false, 'Sans encrier')])
            ChoiceChip(
              label: Text(label),
              selected: filter.inkwell == value,
              onSelected: (s) {
                filter.inkwell = s ? value : null;
                onChanged();
              },
            ),
        ]),
        const SizedBox(height: 16),
        Text('Sets', style: Theme.of(context).textTheme.titleSmall),
        for (final s in sets)
          CheckboxListTile(
            dense: true,
            contentPadding: EdgeInsets.zero,
            controlAffinity: ListTileControlAffinity.leading,
            title: Text(s.name),
            value: filter.sets.contains(s.code),
            onChanged: (_) => toggle(filter.sets, s.code),
          ),
      ],
    );
  }
}

class _Section extends StatelessWidget {
  const _Section(this.title, this.children);

  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: Theme.of(context).textTheme.titleSmall),
            const SizedBox(height: 8),
            Wrap(spacing: 6, runSpacing: 6, children: children),
          ],
        ),
      );
}
