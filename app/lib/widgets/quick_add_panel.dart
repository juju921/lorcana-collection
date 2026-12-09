import 'package:material_ui/material_ui.dart';

import '../app_scope.dart';
import '../models/deck.dart';
import '../models/lorcana_card.dart';
import 'price_alert_button.dart';

/// Ajout rapide : on choisit la destination (ma collection ou un deck),
/// puis on ajuste les quantités avec − / +.
class QuickAddPanel extends StatefulWidget {
  const QuickAddPanel({super.key, required this.card});

  final LorcanaCard card;

  @override
  State<QuickAddPanel> createState() => _QuickAddPanelState();
}

class _QuickAddPanelState extends State<QuickAddPanel> {
  static const _collection = '';
  String _target = _collection; // '' = ma collection, sinon id du deck

  @override
  Widget build(BuildContext context) {
    final scope = AppScope.of(context);
    final card = widget.card;
    return ListenableBuilder(
      listenable: Listenable.merge([scope.collection, scope.decks]),
      builder: (context, _) {
        final decks = scope.decks.decks;
        final deck = _target == _collection ? null : scope.decks.byId(_target);
        if (deck == null) _target = _collection;
        return Card(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                DropdownButtonFormField<String>(
                  key: ValueKey('$_target-${decks.length}'),
                  initialValue: _target,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    border: OutlineInputBorder(),
                    contentPadding: EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
                  ),
                  items: [
                    const DropdownMenuItem(
                      value: _collection,
                      child: Text('Ma collection'),
                    ),
                    for (final d in decks)
                      DropdownMenuItem(
                        value: d.id,
                        child: Text('Deck : ${d.name}'),
                      ),
                  ],
                  onChanged: (v) => setState(() => _target = v ?? _collection),
                ),
                const SizedBox(height: 8),
                if (deck == null) ...[
                  _StepperRow(
                    label: 'Normal',
                    value: scope.collection.quantityOfKind(
                      card.id,
                      foil: false,
                    ),
                    onChange: (d) => scope.collection.adjustQuick(
                      card.id,
                      foil: false,
                      delta: d,
                    ),
                  ),
                  const Divider(height: 1),
                  _StepperRow(
                    label: 'Foil',
                    foil: true,
                    value: scope.collection.quantityOfKind(card.id, foil: true),
                    onChange: (d) => scope.collection.adjustQuick(
                      card.id,
                      foil: true,
                      delta: d,
                    ),
                  ),
                ] else
                  _StepperRow(
                    label: 'Dans le deck',
                    value: deck.cards[card.id] ?? 0,
                    max: deckMaxCopies,
                    onChange: (d) => scope.decks.setQuantity(
                      deck,
                      card.id,
                      (deck.cards[card.id] ?? 0) + d,
                    ),
                  ),
                const SizedBox(height: 8),
                PriceAlertButton(card: card),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _StepperRow extends StatelessWidget {
  const _StepperRow({
    required this.label,
    required this.value,
    required this.onChange,
    this.foil = false,
    this.max,
  });

  final String label;
  final int value;
  final ValueChanged<int> onChange;
  final bool foil;
  final int? max;

  static const _rainbow = LinearGradient(
    colors: [
      Color(0xFFE8B04B),
      Color(0xFFD9483B),
      Color(0xFF7FB547),
      Color(0xFF3A8FD9),
      Color(0xFF8E5BD0),
    ],
  );

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final fg = foil ? Colors.white : scheme.onInverseSurface;
    Widget button(IconData icon, String tip, VoidCallback? onTap) => IconButton(
      tooltip: tip,
      onPressed: onTap,
      icon: Icon(icon),
      color: fg,
      disabledColor: fg.withValues(alpha: 0.35),
      constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
    );
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          Expanded(
            child: Text(label, style: Theme.of(context).textTheme.titleSmall),
          ),
          DecoratedBox(
            decoration: BoxDecoration(
              color: foil ? null : scheme.inverseSurface,
              gradient: foil ? _rainbow : null,
              borderRadius: BorderRadius.circular(24),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                button(
                  Icons.remove_circle_outline,
                  'Retirer un exemplaire',
                  value > 0 ? () => onChange(-1) : null,
                ),
                SizedBox(
                  width: 28,
                  child: Text(
                    '$value',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: fg,
                      fontSize: 18,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                button(
                  Icons.add_circle_outline,
                  'Ajouter un exemplaire',
                  max == null || value < max! ? () => onChange(1) : null,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
