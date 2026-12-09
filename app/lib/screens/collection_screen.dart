import 'package:material_ui/material_ui.dart';

import '../app_scope.dart';
import '../format.dart';
import '../models/collection_entry.dart';
import '../models/lorcana_card.dart';
import 'card_detail_screen.dart';
import 'scan_screen.dart';
import '../widgets/card_image.dart';

class CollectionScreen extends StatelessWidget {
  const CollectionScreen({super.key, this.showAppBar = true});

  /// Faux quand l'écran est affiché dans un onglet de « Ma collection ».
  final bool showAppBar;

  @override
  Widget build(BuildContext context) {
    final scope = AppScope.of(context);
    return Scaffold(
      appBar: showAppBar ? AppBar(title: const Text('Ma collection')) : null,
      // Dans l'onglet « Ma collection », le Scanner est déjà dans la barre.
      floatingActionButton: !showAppBar
          ? null
          : FloatingActionButton.extended(
              onPressed: () => Navigator.of(context)
                  .push(MaterialPageRoute(builder: (_) => const ScanScreen())),
              icon: const Icon(Icons.document_scanner_outlined),
              label: const Text('Scanner'),
            ),
      body: ListenableBuilder(
        listenable: Listenable.merge([scope.collection, scope.prices]),
        builder: (context, _) {
          final entries = scope.collection.entries;
          if (entries.isEmpty) {
            return const Center(
              child: Text(
                'Ajoute des cartes depuis le catalogue,\nou scanne-les avec le bouton Scanner du menu.',
                textAlign: TextAlign.center,
              ),
            );
          }
          var total = 0.0;
          for (final e in entries) {
            final unit =
                scope.prices.priceOf(e.cardId)?.priceFor(foil: e.foil) ?? 0;
            total += unit * e.quantity;
          }
          return Column(
            children: [
              Card(
                margin: const EdgeInsets.all(16),
                child: ListTile(
                  leading: const Icon(Icons.account_balance_wallet_outlined),
                  title: Text('Valeur estimée : ${euros(total)}'),
                  subtitle: Text(
                    '${scope.collection.totalCards} cartes · prix tendance Cardmarket',
                  ),
                ),
              ),
              Expanded(
                child: ListView.builder(
                  itemCount: entries.length,
                  itemBuilder: (_, i) => _EntryTile(entry: entries[i]),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _EntryTile extends StatelessWidget {
  const _EntryTile({required this.entry});

  final CollectionEntry entry;

  @override
  Widget build(BuildContext context) {
    final scope = AppScope.of(context);
    return FutureBuilder<LorcanaCard?>(
      future: scope.api.card(entry.cardId),
      initialData: scope.api.cachedCard(entry.cardId),
      builder: (context, snap) {
        final card = snap.data;
        final unit = scope.prices
            .priceOf(entry.cardId)
            ?.priceFor(foil: entry.foil);
        return ListTile(
          leading: SizedBox(
            width: 40,
            child: CardImage(url: card?.imageSmall, radius: 4),
          ),
          title: Text(card?.fullName ?? 'Chargement…'),
          subtitle: Text(
            [
              if (entry.foil) 'Foil',
              entry.condition.label,
              entry.language,
              euros(unit),
            ].join(' · '),
          ),
          onTap: card == null
              ? null
              : () => Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => CardDetailScreen(card: card),
                  ),
                ),
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              IconButton(
                icon: const Icon(Icons.remove),
                onPressed: () => scope.collection.changeQuantity(entry, -1),
              ),
              Text('${entry.quantity}'),
              IconButton(
                icon: const Icon(Icons.add),
                onPressed: () => scope.collection.changeQuantity(entry, 1),
              ),
            ],
          ),
        );
      },
    );
  }
}
