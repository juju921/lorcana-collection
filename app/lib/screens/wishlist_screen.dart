import 'package:material_ui/material_ui.dart';

import '../app_scope.dart';
import '../format.dart';
import '../models/collection_entry.dart';
import '../models/lorcana_card.dart';
import '../widgets/card_image.dart';
import 'card_detail_screen.dart';

class WishlistScreen extends StatelessWidget {
  const WishlistScreen({super.key, this.showAppBar = true});

  /// Faux quand l'écran est affiché dans un onglet de « Ma collection ».
  final bool showAppBar;

  @override
  Widget build(BuildContext context) {
    final scope = AppScope.of(context);
    return Scaffold(
      appBar: showAppBar ? AppBar(title: const Text('Wishlist')) : null,
      body: ListenableBuilder(
        listenable: Listenable.merge([scope.collection, scope.prices]),
        builder: (context, _) {
          final wishes = scope.collection.wishlist;
          if (wishes.isEmpty) {
            return const Center(
              child: Text('Ajoute des cartes voulues avec le bouton ♡.'),
            );
          }
          return ListView.builder(
            itemCount: wishes.length,
            itemBuilder: (_, i) => _WishTile(wish: wishes[i]),
          );
        },
      ),
    );
  }
}

class _WishTile extends StatelessWidget {
  const _WishTile({required this.wish});

  final WishlistEntry wish;

  @override
  Widget build(BuildContext context) {
    final scope = AppScope.of(context);
    final price = scope.prices.priceOf(wish.cardId)?.trend;
    final target = wish.targetPrice;
    final reached = target != null && price != null && price <= target;
    return FutureBuilder<LorcanaCard?>(
      future: scope.api.card(wish.cardId),
      initialData: scope.api.cachedCard(wish.cardId),
      builder: (context, snap) {
        final card = snap.data;
        return ListTile(
          leading: SizedBox(
              width: 40, child: CardImage(url: card?.imageSmall, radius: 4)),
          title: Text(card?.fullName ?? 'Chargement…'),
          subtitle: Text(
            'Prix : ${euros(price)} · Alerte : ${target == null ? 'aucune' : euros(target)}',
          ),
          trailing: Row(mainAxisSize: MainAxisSize.min, children: [
            if (reached)
              const Tooltip(
                message: 'Prix cible atteint',
                child: Icon(Icons.notifications_active, color: Colors.amber),
              ),
            IconButton(
              tooltip: "Régler l'alerte de prix",
              icon: const Icon(Icons.edit_notifications_outlined),
              onPressed: () => _editTarget(context),
            ),
          ]),
          onTap: card == null
              ? null
              : () => Navigator.of(context).push(MaterialPageRoute(
                    builder: (_) => CardDetailScreen(card: card),
                  )),
        );
      },
    );
  }

  Future<void> _editTarget(BuildContext context) async {
    final store = AppScope.of(context).collection;
    final controller = TextEditingController(
      text: wish.targetPrice?.toStringAsFixed(2) ?? '',
    );
    final value = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Prévenir quand le prix descend sous'),
        content: TextField(
          controller: controller,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: const InputDecoration(suffixText: '€'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, ''),
            child: const Text("Supprimer l'alerte"),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, controller.text),
            child: const Text('Enregistrer'),
          ),
        ],
      ),
    );
    if (value == null) return;
    store.setTargetPrice(
        wish.cardId, double.tryParse(value.replaceAll(',', '.')));
  }
}
