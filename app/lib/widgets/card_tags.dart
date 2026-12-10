import 'package:material_ui/material_ui.dart';

import '../models/lorcana_card.dart';
import 'filter_panel.dart' show inkColors, inkLabels;
import 'rarity_icon.dart';

const rarityLabels = {
  'Common': 'Commune',
  'Uncommon': 'Peu commune',
  'Rare': 'Rare',
  'Super_rare': 'Super rare',
  'Legendary': 'Légendaire',
  'Epic': 'Épique',
  'Enchanted': 'Enchantée',
  'Iconic': 'Iconique',
  'Promo': 'Promo',
};

String rarityLabel(String raw) => rarityLabels[raw] ?? raw.replaceAll('_', ' ');

/// Pastilles « couleur d'encre » et « rareté » d'une carte.
class CardTags extends StatelessWidget {
  const CardTags({super.key, required this.card, this.dense = false});

  final LorcanaCard card;

  /// Version compacte pour la grille, tenue sur une seule ligne.
  final bool dense;

  @override
  Widget build(BuildContext context) {
    final chips = [
      for (final ink in card.allInks)
        _Tag(
          leading: Icon(
            Icons.hexagon,
            size: dense ? 12 : 16,
            color: inkColors[ink] ?? Colors.white54,
          ),
          label: inkLabels[ink] ?? ink,
          dense: dense,
        ),
      if (card.rarity.isNotEmpty)
        _Tag(
          leading: RarityIcon(card.rarity, size: dense ? 12 : 16),
          label: rarityLabel(card.rarity),
          dense: dense,
        ),
    ];
    if (!dense) return Wrap(spacing: 6, runSpacing: 6, children: chips);
    return FittedBox(
      fit: BoxFit.scaleDown,
      alignment: Alignment.centerLeft,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final (i, c) in chips.indexed) ...[
            if (i > 0) const SizedBox(width: 4),
            c,
          ],
        ],
      ),
    );
  }
}

class _Tag extends StatelessWidget {
  const _Tag({required this.leading, required this.label, required this.dense});

  final Widget leading;
  final String label;
  final bool dense;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: dense ? 7 : 10,
        vertical: dense ? 2 : 4,
      ),
      decoration: BoxDecoration(
        color: const Color(0xFF26244A),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.white10),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          leading,
          SizedBox(width: dense ? 4 : 6),
          Text(
            label,
            style: (dense ? text.labelSmall : text.labelMedium)?.copyWith(
              color: Colors.white,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}
