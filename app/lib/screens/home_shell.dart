import 'package:material_ui/material_ui.dart';

import '../theme.dart';
import 'account_screen.dart';
import 'catalog_screen.dart';
import 'collection_hub.dart';
import 'decks_screen.dart';
import 'home_screen.dart';
import 'scan_screen.dart';

/// Navigation : 5 onglets en bas sur mobile (Scanner au centre, mis en
/// avant), menu horizontal en haut sur ordinateur et web large. La wishlist est un onglet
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
        body: Column(
          children: [
            _TopBar(
              items: _items,
              selected: _selectedSlot,
              scanSlot: _scanSlot,
              onSelect: _onSlot,
            ),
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

/// Menu horizontal de la version ordinateur : nom de l'app à gauche, onglets
/// au centre (Scanner en pastille dorée), compte à droite.
class _TopBar extends StatelessWidget {
  const _TopBar({
    required this.items,
    required this.selected,
    required this.scanSlot,
    required this.onSelect,
  });

  final List<(IconData, IconData, String)> items;
  final int selected;
  final int scanSlot;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final width = MediaQuery.sizeOf(context).width;
    final roomy = width >= 1000;
    final showLabels = width >= 840;
    return Material(
      color: AppTheme.night,
      child: SafeArea(
        bottom: false,
        child: Container(
          height: 64,
          padding: const EdgeInsets.symmetric(horizontal: 20),
          decoration: const BoxDecoration(
            border: Border(bottom: BorderSide(color: Colors.white12)),
          ),
          child: Row(
            children: [
              InkWell(
                borderRadius: BorderRadius.circular(8),
                onTap: () => onSelect(0),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 4,
                    vertical: 8,
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.auto_awesome, color: AppTheme.gold),
                      if (roomy) ...[
                        const SizedBox(width: 8),
                        Text(
                          'Lorcana Collection',
                          style: text.titleMedium?.copyWith(
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              const Spacer(),
              for (final (i, (icon, selectedIcon, label)) in items.indexed)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: i == scanSlot
                      ? FilledButton.icon(
                          onPressed: () => onSelect(i),
                          style: FilledButton.styleFrom(
                            backgroundColor: AppTheme.gold,
                            foregroundColor: AppTheme.night,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 18,
                              vertical: 14,
                            ),
                          ),
                          icon: Icon(icon),
                          label: Text(label),
                        )
                      : _TopTab(
                          icon: i == selected ? selectedIcon : icon,
                          label: label,
                          selected: i == selected,
                          showLabel: showLabels,
                          onTap: () => onSelect(i),
                        ),
                ),
              const Spacer(),
              IconButton(
                tooltip: 'Mon compte',
                onPressed: () => openAccount(context),
                icon: const Icon(Icons.account_circle_outlined, size: 30),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TopTab extends StatelessWidget {
  const _TopTab({
    required this.icon,
    required this.label,
    required this.selected,
    required this.showLabel,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool selected;
  final bool showLabel;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = selected ? AppTheme.gold : Colors.white70;
    return Tooltip(
      message: showLabel ? '' : label,
      child: Semantics(
        selected: selected,
        button: true,
        label: showLabel ? null : label,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(8),
          child: Container(
            height: 64,
            padding: const EdgeInsets.symmetric(horizontal: 14),
            decoration: BoxDecoration(
              border: Border(
                bottom: BorderSide(
                  color: selected ? AppTheme.gold : Colors.transparent,
                  width: 3,
                ),
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(icon, color: color, size: 22),
                if (showLabel) ...[
                  const SizedBox(width: 8),
                  Text(
                    label,
                    style: Theme.of(context).textTheme.titleSmall?.copyWith(
                      color: color,
                      fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
