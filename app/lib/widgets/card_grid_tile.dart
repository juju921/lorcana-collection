import 'package:material_ui/material_ui.dart';

import '../app_scope.dart';
import '../format.dart';
import '../models/lorcana_card.dart';
import '../screens/card_detail_screen.dart';
import 'card_image.dart';
import 'filter_panel.dart';

class CardGridTile extends StatelessWidget {
  const CardGridTile({super.key, required this.card, this.subtitle});

  final LorcanaCard card;
  final String? subtitle;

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
            ],
          );
        },
      ),
    );
  }
}

/// Grille responsive : plus de colonnes sur tablette et desktop.
SliverGridDelegate cardGridDelegate({double aspectRatio = 0.58}) =>
    SliverGridDelegateWithMaxCrossAxisExtent(
      maxCrossAxisExtent: 180,
      childAspectRatio: aspectRatio,
      crossAxisSpacing: 12,
      mainAxisSpacing: 12,
    );
