import 'package:material_ui/material_ui.dart';

import '../app_scope.dart';
import '../format.dart';
import '../models/lorcana_card.dart';
import '../models/market_movers.dart';
import '../models/price_alert.dart';
import '../theme.dart';
import '../widgets/card_image.dart';
import '../widgets/set_grid.dart';
import 'card_detail_screen.dart';
import 'coach_screen.dart';
import 'lore_counter_screen.dart';
import 'offline_coach_screen.dart';
import 'scan_screen.dart';

/// Onglets vers lesquels l'accueil peut renvoyer.
enum HomeTarget { catalog, collection, decks, wishlist, account, scan }

/// Page d'accueil : la valeur de la collection, les actions principales et
/// les cartes dont le prix bouge en ce moment.
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key, required this.onOpen});

  final void Function(HomeTarget target) onOpen;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  Future<List<LorcanaCard>>? _cards;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _cards ??= AppScope.of(context).api.allCards();
  }

  @override
  Widget build(BuildContext context) {
    final scope = AppScope.of(context);
    return Scaffold(
      body: SafeArea(
        child: ListenableBuilder(
          listenable: Listenable.merge([
            scope.collection,
            scope.prices,
            scope.decks,
            scope.account,
            scope.alerts,
          ]),
          builder: (context, _) => FutureBuilder<List<LorcanaCard>>(
            future: _cards,
            builder: (context, snap) {
              final byId = {
                for (final c in snap.data ?? const <LorcanaCard>[]) c.id: c,
              };
              return LayoutBuilder(
                builder: (context, box) {
                  final wide = box.maxWidth >= 900;
                  final pad = wide ? 32.0 : 16.0;
                  return ListView(
                    padding: EdgeInsets.fromLTRB(pad, pad, pad, 32),
                    children: [
                      Center(
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 1100),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              _Hero(onOpen: widget.onOpen, wide: wide),
                              _AlertsBanner(byId: byId),
                              const SizedBox(height: 24),
                              _Stats(onOpen: widget.onOpen, wide: wide),
                              const SizedBox(height: 12),
                              const _LoreBanner(),
                              const SizedBox(height: 32),
                              _Movers(
                                byId: byId,
                                loading: !snap.hasData && !snap.hasError,
                              ),
                              if (snap.hasData) ...[
                                const SizedBox(height: 32),
                                const _SectionTitle(
                                  title: 'Explorer les sets',
                                  subtitle: 'Touche un set pour voir toutes ses cartes',
                                ),
                                const SizedBox(height: 12),
                                SetGrid(cards: snap.data!),
                              ],
                              if (scope.collection.entries.isNotEmpty) ...[
                                const SizedBox(height: 32),
                                _TopOwned(byId: byId),
                              ],
                              const SizedBox(height: 32),
                              _Footer(),
                            ],
                          ),
                        ),
                      ),
                    ],
                  );
                },
              );
            },
          ),
        ),
      ),
    );
  }
}

class _Hero extends StatelessWidget {
  const _Hero({required this.onOpen, required this.wide});

  final void Function(HomeTarget) onOpen;
  final bool wide;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final scope = AppScope.of(context);
    final greeting = scope.account.signedIn ? 'Bon retour' : 'Bienvenue';
    return Container(
      padding: EdgeInsets.all(wide ? 40 : 24),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF2A2F55), Color(0xFF1B1F3B), Color(0xFF3A2C1A)],
        ),
        border: Border.all(color: AppTheme.gold.withValues(alpha: 0.35)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.auto_awesome, color: AppTheme.gold, size: 20),
              const SizedBox(width: 8),
              Text(
                greeting.toUpperCase(),
                style: text.labelLarge?.copyWith(
                  color: AppTheme.gold,
                  letterSpacing: 1.5,
                ),
              ),
              const Spacer(),
              // Sur mobile, le compte s'ouvre d'ici (sur ordinateur, depuis
              // le bas du menu latéral).
              if (MediaQuery.sizeOf(context).width < 720)
                IconButton(
                  tooltip: 'Mon compte',
                  onPressed: () => onOpen(HomeTarget.account),
                  icon: Icon(
                    scope.account.signedIn
                        ? Icons.account_circle
                        : Icons.account_circle_outlined,
                    size: 30,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            wide
                ? 'Ta collection Lorcana,\ncotée chaque jour en euros.'
                : 'Ta collection Lorcana, cotée chaque jour en euros.',
            style: (wide ? text.displaySmall : text.headlineSmall)?.copyWith(
              fontWeight: FontWeight.w700,
              height: 1.15,
            ),
          ),
          const SizedBox(height: 12),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: Text(
              'Retrouve toutes les cartes, suis l\'évolution de leur prix, '
              'scanne tes cartes pour les ajouter et construis tes decks.',
              style: (wide ? text.bodyLarge : text.bodyMedium)?.copyWith(
                color: Colors.white70,
              ),
            ),
          ),
          SizedBox(height: wide ? 24 : 20),
          _HeroActions(onOpen: onOpen, wide: wide),
        ],
      ),
    );
  }
}

class _HeroActions extends StatelessWidget {
  const _HeroActions({required this.onOpen, required this.wide});

  final void Function(HomeTarget) onOpen;
  final bool wide;

  @override
  Widget build(BuildContext context) {
    const pad = EdgeInsets.symmetric(horizontal: 20, vertical: 16);
    final catalog = FilledButton.icon(
      onPressed: () => onOpen(HomeTarget.catalog),
      icon: const Icon(Icons.grid_view),
      label: const Text('Parcourir le catalogue'),
      style: FilledButton.styleFrom(
        backgroundColor: AppTheme.gold,
        foregroundColor: AppTheme.night,
        padding: pad,
      ),
    );
    final scan = OutlinedButton.icon(
      onPressed: () =>
          Navigator.of(context)
              .push(MaterialPageRoute(builder: (_) => const ScanScreen())),
      icon: const Icon(Icons.document_scanner_outlined),
      label: Text(wide ? 'Scanner une carte' : 'Scanner'),
      style: OutlinedButton.styleFrom(padding: pad),
    );
    final deck = OutlinedButton.icon(
      onPressed: () => onOpen(HomeTarget.decks),
      icon: const Icon(Icons.layers_outlined),
      label: Text(wide ? 'Créer un deck' : 'Mes decks'),
      style: OutlinedButton.styleFrom(padding: pad),
    );
    final coach = OutlinedButton.icon(
      onPressed: () => Navigator.of(context)
          .push(MaterialPageRoute(builder: (_) => const CoachScreen())),
      icon: const Icon(Icons.psychology_alt, color: AppTheme.gold),
      label: const Text('Coach IA'),
      style: OutlinedButton.styleFrom(padding: pad),
    );
    final learn = OutlinedButton.icon(
      onPressed: () => Navigator.of(context)
          .push(MaterialPageRoute(builder: (_) => const OfflineCoachScreen())),
      icon: const Icon(Icons.school_outlined, color: AppTheme.gold),
      label: const Text('Apprendre'),
      style: OutlinedButton.styleFrom(padding: pad),
    );
    if (wide) {
      return Wrap(spacing: 12, runSpacing: 12, children: [catalog, scan, deck, coach, learn]);
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        catalog,
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(child: scan),
            const SizedBox(width: 10),
            Expanded(child: deck),
          ],
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(child: coach),
            const SizedBox(width: 10),
            Expanded(child: learn),
          ],
        ),
      ],
    );
  }
}

class _Stats extends StatelessWidget {
  const _Stats({required this.onOpen, required this.wide});

  final void Function(HomeTarget) onOpen;
  final bool wide;

  @override
  Widget build(BuildContext context) {
    final scope = AppScope.of(context);
    var total = 0.0;
    for (final e in scope.collection.entries) {
      total +=
          (scope.prices.priceOf(e.cardId)?.priceFor(foil: e.foil) ?? 0) *
          e.quantity;
    }
    final tiles = [
      _StatTile(
        compact: !wide,
        icon: Icons.account_balance_wallet_outlined,
        label: 'Valeur collection',
        value: euros(total),
        onTap: () => onOpen(HomeTarget.collection),
      ),
      _StatTile(
        compact: !wide,
        icon: Icons.collections_bookmark_outlined,
        label: 'Cartes possédées',
        value: '${scope.collection.totalCards}',
        onTap: () => onOpen(HomeTarget.collection),
      ),
      _StatTile(
        compact: !wide,
        icon: Icons.layers_outlined,
        label: 'Decks',
        value: '${scope.decks.decks.length}',
        onTap: () => onOpen(HomeTarget.decks),
      ),
      _StatTile(
        compact: !wide,
        icon: Icons.favorite_border,
        label: 'Wishlist',
        value: '${scope.collection.wishlist.length}',
        onTap: () => onOpen(HomeTarget.wishlist),
      ),
    ];
    return LayoutBuilder(
      builder: (context, box) {
        final perRow = box.maxWidth >= 700 ? 4 : 2;
        final w = (box.maxWidth - 12 * (perRow - 1)) / perRow;
        return Wrap(
          spacing: 12,
          runSpacing: 12,
          children: [for (final t in tiles) SizedBox(width: w, child: t)],
        );
      },
    );
  }
}

class _StatTile extends StatelessWidget {
  const _StatTile({
    required this.compact,
    required this.icon,
    required this.label,
    required this.value,
    required this.onTap,
  });

  final bool compact;
  final IconData icon;
  final String label;
  final String value;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    if (compact) {
      return Card(
        margin: EdgeInsets.zero,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              children: [
                Icon(icon, color: AppTheme.gold, size: 22),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        value,
                        maxLines: 1,
                        style: text.titleMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      Text(
                        label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: text.bodySmall?.copyWith(color: Colors.white70),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }
    return Card(
      margin: EdgeInsets.zero,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(icon, color: AppTheme.gold),
              const SizedBox(height: 12),
              Text(
                value,
                style: text.headlineSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: text.bodyMedium?.copyWith(color: Colors.white70),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Cartes suivies dont le prix a fortement monté.
class _AlertsBanner extends StatelessWidget {
  const _AlertsBanner({required this.byId});

  final Map<String, LorcanaCard> byId;

  @override
  Widget build(BuildContext context) {
    final scope = AppScope.of(context);
    final hits = triggeredAlerts(
      scope.alerts.alerts,
      (id, {required foil}) => scope.prices.priceOf(id)?.priceFor(foil: foil),
    ).where((t) => byId.containsKey(t.alert.cardId)).toList();
    if (hits.isEmpty) return const SizedBox.shrink();
    final text = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.only(top: 24),
      child: Card(
        margin: EdgeInsets.zero,
        color: const Color(0xFF1E3A2A),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: const BorderSide(color: Color(0xFF5BD18B)),
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 8, 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  const Icon(
                    Icons.notifications_active,
                    color: Color(0xFF5BD18B),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      hits.length == 1
                          ? 'Alerte : une carte a pris de la valeur'
                          : 'Alerte : ${hits.length} cartes ont pris de la valeur',
                      style: text.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              for (final t in hits)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: SizedBox(
                    width: 36,
                    child: CardImage(
                      url: byId[t.alert.cardId]!.imageSmall,
                      radius: 4,
                    ),
                  ),
                  title: Text(
                    byId[t.alert.cardId]!.fullName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  subtitle: Text(
                    '${euros(t.alert.basePrice)} → ${euros(t.currentPrice)}'
                    '${t.alert.foil ? ' · Foil' : ''}',
                  ),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        '+${(t.change * 100).round()} %',
                        style: const TextStyle(
                          color: Color(0xFF5BD18B),
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      IconButton(
                        tooltip: 'Vu : repartir de ce prix',
                        onPressed: () =>
                            scope.alerts.rebase(t.alert.cardId, t.currentPrice),
                        icon: const Icon(Icons.check),
                      ),
                    ],
                  ),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) =>
                          CardDetailScreen(card: byId[t.alert.cardId]!),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _LoreBanner extends StatelessWidget {
  const _LoreBanner();

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    void open() =>
        Navigator.of(context)
            .push(MaterialPageRoute(builder: (_) => const LoreCounterScreen()));
    return Card(
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: AppTheme.gold.withValues(alpha: 0.35)),
      ),
      child: InkWell(
        onTap: open,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: AppTheme.gold.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(
                  Icons.emoji_events_outlined,
                  color: AppTheme.gold,
                  size: 28,
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Compteur de lore',
                      style: text.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      'Pour tes parties à deux : le premier à 20 lore gagne.',
                      style: text.bodyMedium?.copyWith(color: Colors.white70),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              FilledButton.tonal(onPressed: open, child: const Text('Lancer')),
            ],
          ),
        ),
      ),
    );
  }
}

class _Movers extends StatefulWidget {
  const _Movers({required this.byId, required this.loading});

  final Map<String, LorcanaCard> byId;
  final bool loading;

  @override
  State<_Movers> createState() => _MoversState();
}

class _MoversState extends State<_Movers> {
  bool _up = true;
  final _scroll = ScrollController();

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scope = AppScope.of(context);
    final movers = marketMovers(scope.prices.all);
    final list = (_up ? movers.up : movers.down)
        .where((m) => widget.byId.containsKey(m.cardId))
        .toList();
    final updated = scope.prices.updatedAt;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _SectionTitle(
          title: 'Les prix qui bougent',
          subtitle: updated == null
              ? 'Prix tendance Cardmarket comparés à leur moyenne sur 30 jours'
              : 'Prix du ${_date(updated)}, comparés à leur moyenne sur 30 jours',
          trailing: SegmentedButton<bool>(
            showSelectedIcon: false,
            segments: const [
              ButtonSegment(
                value: true,
                icon: Icon(Icons.trending_up),
                label: Text('Hausse'),
              ),
              ButtonSegment(
                value: false,
                icon: Icon(Icons.trending_down),
                label: Text('Baisse'),
              ),
            ],
            selected: {_up},
            onSelectionChanged: (s) => setState(() => _up = s.first),
          ),
        ),
        const SizedBox(height: 12),
        if (widget.loading)
          const SizedBox(
            height: 260,
            child: Center(child: CircularProgressIndicator()),
          )
        else if (list.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 24),
            child: Text('Pas encore assez de données de prix.'),
          )
        else
          SizedBox(
            height: 292,
            // Barre de défilement visible : sur ordinateur, la souris ne fait
            // pas défiler une liste horizontale.
            child: Scrollbar(
              controller: _scroll,
              thumbVisibility: true,
              child: ListView.separated(
                controller: _scroll,
                padding: const EdgeInsets.only(bottom: 14),
                scrollDirection: Axis.horizontal,
                itemCount: list.length,
                separatorBuilder: (_, _) => const SizedBox(width: 12),
                itemBuilder: (_, i) {
                  final m = list[i];
                  return _MoverCard(card: widget.byId[m.cardId]!, move: m);
                },
              ),
            ),
          ),
      ],
    );
  }
}

class _MoverCard extends StatelessWidget {
  const _MoverCard({required this.card, required this.move});

  final LorcanaCard card;
  final PriceMove move;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final up = move.change > 0;
    final color = up ? const Color(0xFF5BD18B) : const Color(0xFFFF7A7A);
    final pct = '${up ? '+' : '−'}${(move.change.abs() * 100).round()} %';
    return SizedBox(
      width: 150,
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: () => Navigator.of(
          context,
        ).push(MaterialPageRoute(builder: (_) => CardDetailScreen(card: card))),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Stack(
              children: [
                CardImage(url: card.imageSmall),
                Positioned(
                  top: 6,
                  right: 6,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: AppTheme.night.withValues(alpha: 0.85),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      pct,
                      style: text.labelMedium?.copyWith(
                        color: color,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              card.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: text.bodyMedium?.copyWith(fontWeight: FontWeight.w600),
            ),
            Text(
              euros(move.price),
              style: text.bodySmall?.copyWith(color: Colors.white70),
            ),
          ],
        ),
      ),
    );
  }
}

/// Les cartes de la collection qui valent le plus.
class _TopOwned extends StatelessWidget {
  const _TopOwned({required this.byId});

  final Map<String, LorcanaCard> byId;

  @override
  Widget build(BuildContext context) {
    final scope = AppScope.of(context);
    final best = <String, double>{};
    for (final e in scope.collection.entries) {
      final p = scope.prices.priceOf(e.cardId)?.priceFor(foil: e.foil);
      if (p == null || !byId.containsKey(e.cardId)) continue;
      if (p > (best[e.cardId] ?? 0)) best[e.cardId] = p;
    }
    final top = best.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    if (top.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const _SectionTitle(
          title: 'Mes cartes les plus précieuses',
          subtitle: 'Au prix tendance du jour',
        ),
        const SizedBox(height: 8),
        Card(
          margin: EdgeInsets.zero,
          child: Column(
            children: [
              for (final (i, e) in top.take(5).indexed)
                ListTile(
                  leading: SizedBox(
                    width: 36,
                    child: CardImage(url: byId[e.key]!.imageSmall, radius: 4),
                  ),
                  title: Text(
                    byId[e.key]!.fullName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  subtitle: Text(byId[e.key]!.setName),
                  trailing: Text(
                    euros(e.value),
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      color: AppTheme.gold,
                    ),
                  ),
                  shape: i == 0
                      ? null
                      : const Border(top: BorderSide(color: Colors.white10)),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => CardDetailScreen(card: byId[e.key]!),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle({required this.title, this.subtitle, this.trailing});

  final String title;
  final String? subtitle;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final heading = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: text.titleLarge?.copyWith(fontWeight: FontWeight.w700),
        ),
        if (subtitle != null)
          Text(
            subtitle!,
            style: text.bodyMedium?.copyWith(color: Colors.white60),
          ),
      ],
    );
    if (trailing == null) return heading;
    return Wrap(
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 16,
      runSpacing: 12,
      children: [heading, trailing!],
    );
  }
}

class _Footer extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Text(
      'Données des cartes : Lorcast. Prix : fichier public quotidien de '
      'Cardmarket. Images des boîtes : TCGplayer (via tcgcsv.com). Application non officielle, sans lien avec Disney ou '
      'Ravensburger.',
      textAlign: TextAlign.center,
      style: Theme.of(context).textTheme.bodySmall
          ?.copyWith(color: Colors.white38),
    );
  }
}

String _date(DateTime d) =>
    '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';
