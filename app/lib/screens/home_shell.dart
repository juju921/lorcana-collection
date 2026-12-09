import 'package:material_ui/material_ui.dart';

import '../theme.dart';
import 'account_screen.dart';
import 'catalog_screen.dart';
import 'collection_hub.dart';
import 'decks_screen.dart';
import 'home_screen.dart';
import 'scan_screen.dart';

/// Navigation : 5 onglets en bas sur mobile (Scanner au centre, mis en
/// avant), rail latéral sur ordinateur et web large. La wishlist est un onglet
/// de « Collection » et le compte s'ouvre depuis l'avatar de l'accueil.
class HomeShell extends StatefulWidget {
  const HomeShell({super.key});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  // Index des pages (le Scanner n'est pas une page : il s'ouvre par-dessus).
  static const _home = 0, _catalog = 1, _collection = 2, _decks = 3;
  static const _scanSlot = 2; // position du Scanner dans la barre

  int _page = _home;
  final _collectionTab = ValueNotifier(0);

  late final List<Widget> _pages = [
    HomeScreen(onOpen: _open),
    const CatalogScreen(),
    CollectionHub(tab: _collectionTab),
    const DecksScreen(),
  ];

  @override
  void dispose() {
    _collectionTab.dispose();
    super.dispose();
  }

  void _open(HomeTarget target) {
    switch (target) {
      case HomeTarget.catalog:
        setState(() => _page = _catalog);
      case HomeTarget.collection:
        _collectionTab.value = 0;
        setState(() => _page = _collection);
      case HomeTarget.wishlist:
        _collectionTab.value = 1;
        setState(() => _page = _collection);
      case HomeTarget.decks:
        setState(() => _page = _decks);
      case HomeTarget.account:
        openAccount(context);
      case HomeTarget.scan:
        _openScanner();
    }
  }

  void _openScanner() =>
      Navigator.of(context)
          .push(MaterialPageRoute(builder: (_) => const ScanScreen()));

  // Barre : Accueil, Catalogue, [Scanner], Collection, Decks.
  int get _selectedSlot => _page < _scanSlot ? _page : _page + 1;

  void _onSlot(int slot) {
    if (slot == _scanSlot) {
      _openScanner();
      return;
    }
    setState(() => _page = slot < _scanSlot ? slot : slot - 1);
  }

  static const _items = [
    (Icons.home_outlined, Icons.home, 'Accueil'),
    (Icons.grid_view_outlined, Icons.grid_view, 'Catalogue'),
    (Icons.document_scanner_outlined, Icons.document_scanner, 'Scanner'),
    (
      Icons.collections_bookmark_outlined,
      Icons.collections_bookmark,
      'Collection',
    ),
    (Icons.layers_outlined, Icons.layers, 'Decks'),
  ];

  /// Icône du Scanner : pastille dorée pour qu'on la repère tout de suite.
  Widget _scanIcon() => Container(
    width: 52,
    height: 34,
    decoration: BoxDecoration(
      color: AppTheme.gold,
      borderRadius: BorderRadius.circular(17),
    ),
    child: const Icon(Icons.document_scanner_outlined, color: AppTheme.night),
  );

  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.sizeOf(context).width >= 720;
    final body = IndexedStack(index: _page, children: _pages);
    if (wide) {
      return Scaffold(
        body: Row(
          children: [
            NavigationRail(
              selectedIndex: _selectedSlot,
              onDestinationSelected: _onSlot,
              labelType: NavigationRailLabelType.all,
              trailing: Expanded(
                child: Align(
                  alignment: Alignment.bottomCenter,
                  child: Padding(
                    padding: const EdgeInsets.only(bottom: 16),
                    child: IconButton(
                      tooltip: 'Mon compte',
                      onPressed: () => openAccount(context),
                      icon: const Icon(Icons.account_circle_outlined, size: 30),
                    ),
                  ),
                ),
              ),
              destinations: [
                for (final (i, (icon, selected, label)) in _items.indexed)
                  NavigationRailDestination(
                    icon: i == _scanSlot ? _scanIcon() : Icon(icon),
                    selectedIcon: i == _scanSlot ? _scanIcon() : Icon(selected),
                    label: Text(label),
                  ),
              ],
            ),
            const VerticalDivider(width: 1),
            Expanded(child: body),
          ],
        ),
      );
    }
    return Scaffold(
      body: body,
      bottomNavigationBar: NavigationBar(
        selectedIndex: _selectedSlot,
        onDestinationSelected: _onSlot,
        labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
        destinations: [
          for (final (i, (icon, selected, label)) in _items.indexed)
            NavigationDestination(
              icon: i == _scanSlot ? _scanIcon() : Icon(icon),
              selectedIcon: i == _scanSlot ? _scanIcon() : Icon(selected),
              label: label,
              tooltip: i == _scanSlot ? 'Scanner une carte' : null,
            ),
        ],
      ),
    );
  }
}

/// Ouvre l'écran du compte par-dessus la navigation.
void openAccount(BuildContext context) =>
    Navigator.of(context)
        .push(MaterialPageRoute(builder: (_) => const AccountScreen()));
