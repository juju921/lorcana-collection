import 'package:material_ui/material_ui.dart';

import '../app_scope.dart';
import '../format.dart';
import '../models/deck.dart';
import '../models/lorcana_card.dart';
import '../screens/card_detail_screen.dart';
import 'card_image.dart';
import 'filter_panel.dart';

class CardGridTile extends StatelessWidget {
  const CardGridTile({super.key, required this.card, this.subtitle, this.deck});

  final LorcanaCard card;
  final String? subtitle;

  /// Si présent, affiche les boutons pour ajouter ou retirer la carte du deck.
  final Deck? deck;

  @override
  Widget build(BuildContext context) {
    final scope = AppScope.of(context);
    return InkWell(
      borderRadius: BorderRadius.circular(8),
      onTap: () => Navigator.of(context).push(MaterialPageRoute(
        builder: (_) => CardDetailScreen(card: card),
      )),
      child: ListenableBuilder(
        listenable: Listenable.merge([scope.prices, scope.collection]),
        builder: (context, _) {
          final owned = scope.collection.quantityOf(card.id);
          final price = scope.prices.priceOf(card.id)?.trend;
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Stack(children: [
                CardImage(url: card.imageSmall),
                if (owned > 0)
                  Positioned(
                    top: 6,
                    right: 6,
                    child: Badge(label: Text('x$owned')),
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
                    child: Tooltip(
                      message: inkLabels[ink] ?? ink,
                      child: CircleAvatar(
                          radius: 5, backgroundColor: inkColors[ink]),
                    ),
                  ),
                Expanded(
                  child: Text(subtitle ?? euros(price),
                      textAlign: TextAlign.end,
                      style: Theme.of(context).textTheme.labelMedium),
                ),
              ]),
              if (deck != null) _DeckStepper(deck: deck!, card: card),
            ],
          );
        },
      ),
    );
  }
}

/// Grille responsive : plus de colonnes sur tablette et desktop.
SliverGridDelegate cardGridDelegate({bool deckMode = false}) =>
    SliverGridDelegateWithMaxCrossAxisExtent(
      maxCrossAxisExtent: 180,
      childAspectRatio: deckMode ? 0.5 : 0.58,
      crossAxisSpacing: 12,
      mainAxisSpacing: 12,
    );

class _DeckStepper extends StatelessWidget {
  const _DeckStepper({required this.deck, required this.card});

  final Deck deck;
  final LorcanaCard card;

  @override
  Widget build(BuildContext context) {
    final store = AppScope.of(context).decks;
    final qty = deck.cards[card.id] ?? 0;
    return Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
      IconButton(
        visualDensity: VisualDensity.compact,
        tooltip: 'Retirer du deck',
        icon: const Icon(Icons.remove_circle_outline),
        onPressed: qty == 0 ? null : () => store.setQuantity(deck, card.id, qty - 1),
      ),
      Text('$qty', style: Theme.of(context).textTheme.titleMedium),
      IconButton(
        visualDensity: VisualDensity.compact,
        tooltip: 'Ajouter au deck',
        icon: const Icon(Icons.add_circle),
        onPressed: () => store.setQuantity(deck, card.id, qty + 1),
      ),
    ]);
  }
}
