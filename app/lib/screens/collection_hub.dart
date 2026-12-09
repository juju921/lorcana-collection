import 'package:material_ui/material_ui.dart';

import 'collection_screen.dart';
import 'wishlist_screen.dart';

/// « Ma collection » : les cartes possédées et la wishlist, en deux onglets.
class CollectionHub extends StatefulWidget {
  const CollectionHub({super.key, required this.tab});

  /// Onglet à afficher (0 = mes cartes, 1 = wishlist), piloté par l'accueil.
  final ValueNotifier<int> tab;

  @override
  State<CollectionHub> createState() => _CollectionHubState();
}

class _CollectionHubState extends State<CollectionHub>
    with SingleTickerProviderStateMixin {
  late final _controller = TabController(
    length: 2,
    vsync: this,
    initialIndex: widget.tab.value,
  );

  @override
  void initState() {
    super.initState();
    widget.tab.addListener(_sync);
  }

  void _sync() => _controller.animateTo(widget.tab.value);

  @override
  void dispose() {
    widget.tab.removeListener(_sync);
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Ma collection'),
        bottom: TabBar(
          controller: _controller,
          tabs: const [
            Tab(
              icon: Icon(Icons.collections_bookmark_outlined),
              text: 'Mes cartes',
            ),
            Tab(icon: Icon(Icons.favorite_border), text: 'Wishlist'),
          ],
        ),
      ),
      body: TabBarView(
        controller: _controller,
        children: const [
          CollectionScreen(showAppBar: false),
          WishlistScreen(showAppBar: false),
        ],
      ),
    );
  }
}
