import 'package:material_ui/material_ui.dart';

import 'account_screen.dart';
import 'catalog_screen.dart';
import 'collection_screen.dart';
import 'decks_screen.dart';
import 'home_screen.dart';
import 'wishlist_screen.dart';

/// Navigation : barre en bas sur mobile, rail latéral sur desktop et web large.
class HomeShell extends StatefulWidget {
  const HomeShell({super.key});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _index = 0;

  late final List<Widget> _pages = [
    HomeScreen(onOpen: (t) => setState(() => _index = t.index + 1)),
    const CatalogScreen(),
    const CollectionScreen(),
    const DecksScreen(),
    const WishlistScreen(),
    const AccountScreen(),
  ];
  static const _destinations = [
    (Icons.home_outlined, Icons.home, 'Accueil'),
    (Icons.grid_view_outlined, Icons.grid_view, 'Catalogue'),
    (Icons.collections_bookmark_outlined, Icons.collections_bookmark, 'Collection'),
    (Icons.layers_outlined, Icons.layers, 'Decks'),
    (Icons.favorite_border, Icons.favorite, 'Wishlist'),
    (Icons.person_outline, Icons.person, 'Compte'),
  ];

  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.sizeOf(context).width >= 720;
    final body = IndexedStack(index: _index, children: _pages);
    if (wide) {
      return Scaffold(
        body: Row(children: [
          NavigationRail(
            selectedIndex: _index,
            onDestinationSelected: (i) => setState(() => _index = i),
            labelType: NavigationRailLabelType.all,
            destinations: [
              for (final (icon, selected, label) in _destinations)
                NavigationRailDestination(
                  icon: Icon(icon),
                  selectedIcon: Icon(selected),
                  label: Text(label),
                ),
            ],
          ),
          const VerticalDivider(width: 1),
          Expanded(child: body),
        ]),
      );
    }
    return Scaffold(
      body: body,
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: (i) => setState(() => _index = i),
        destinations: [
          for (final (icon, selected, label) in _destinations)
            NavigationDestination(
              icon: Icon(icon),
              selectedIcon: Icon(selected),
              label: label,
            ),
        ],
      ),
    );
  }
}
