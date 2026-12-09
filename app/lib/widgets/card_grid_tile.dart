import 'package:material_ui/material_ui.dart';

import '../app_scope.dart';
import '../format.dart';
import '../models/lorcana_card.dart';
import '../screens/card_detail_screen.dart';
import 'card_image.dart';
import 'foil_effect.dart';
import 'filter_panel.dart';

class CardGridTile extends StatelessWidget {
  const CardGridTile({
    super.key,
    required this.card,
    this.subtitle,
    this.foil = false,
  });

  final LorcanaCard card;
  final String? subtitle;

  /// Affiche la version foil (reflet et prix foil en premier).
  final bool foil;

  @override
  Widget build(BuildContext context) {
    final scope = AppScope.of(context);
    return InkWell(
      borderRadius: BorderRadius.circular(8),
      onTap: () => Navigator.of(
        context,
      ).push(MaterialPageRoute(builder: (_) => CardDetailScreen(card: card))),
      child: ListenableBuilder(
        listenable: Listenable.merge([scope.prices, scope.collection]),
        builder: (context, _) {
          final owned = scope.collection.quantityOf(card.id);
          final p = scope.prices.priceOf(card.id);
          final style = Theme.of(context).textTheme.labelMedium;
          final normal = Text(euros(p?.trend), style: style);
          final foilPrice = p?.trendFoil == null
              ? null
              : FoilText('✦ ${euros(p!.trendFoil)}', style: style);
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Stack(
                children: [
                  FoilShimmer(
                    enabled: foil,
                    child: CardImage(url: card.imageSmall),
                  ),
                  if (owned > 0)
                    Positioned(
                      top: 6,
                      right: 6,
                      child: Badge(label: Text('x$owned')),
                    ),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                card.fullName,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.labelLarge,
              ),
              Row(
                children: [
                  for (final ink in card.allInks)
                    Padding(
                      padding: const EdgeInsets.only(right: 4),
                      child: Tooltip(
                        message: inkLabels[ink] ?? ink,
                        child: CircleAvatar(
                          radius: 5,
                          backgroundColor: inkColors[ink],
                        ),
                      ),
                    ),
                  Expanded(
                    child: subtitle != null
                        ? Text(
                            subtitle!,
                            textAlign: TextAlign.end,
                            style: style,
                          )
                        // Les deux prix : normal et foil (✦), le mode choisi
                        // en premier.
                        : FittedBox(
                            alignment: Alignment.centerRight,
                            fit: BoxFit.scaleDown,
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: foil
                                  ? [
                                      ?foilPrice,
                                      if (foilPrice != null)
                                        const SizedBox(width: 6),
                                      normal,
                                    ]
                                  : [
                                      normal,
                                      if (foilPrice != null)
                                        const SizedBox(width: 6),
                                      ?foilPrice,
                                    ],
                            ),
                          ),
                  ),
                ],
              ),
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
