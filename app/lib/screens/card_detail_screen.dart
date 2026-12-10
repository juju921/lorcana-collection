import 'package:fl_chart/fl_chart.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../app_scope.dart';
import '../format.dart';
import '../models/card_price.dart';
import '../models/collection_entry.dart';
import '../models/deck.dart';
import '../models/lorcana_card.dart';
import '../widgets/card_tags.dart';
import '../widgets/card_image.dart';
import '../widgets/foil_effect.dart';
import '../widgets/quick_add_panel.dart';

class CardDetailScreen extends StatelessWidget {
  const CardDetailScreen({super.key, required this.card});

  final LorcanaCard card;

  /// Recherche de la carte sur Cardmarket, quand on ne connaît pas son id.
  Uri get _cardmarketSearchUrl => Uri.https(
    'www.cardmarket.com',
    '/fr/Lorcana/Products/Search',
    {'searchString': card.fullName},
  );

  @override
  Widget build(BuildContext context) {
    final scope = AppScope.of(context);
    final wide = MediaQuery.sizeOf(context).width > 800;
    final image = ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 360),
      child: _FoilToggleImage(card: card),
    );
    final details = ListenableBuilder(
      listenable: Listenable.merge([scope.prices, scope.collection]),
      builder: (context, _) {
        final price = scope.prices.priceOf(card.id);
        final wished = scope.collection.isWished(card.id);
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              card.fullName,
              style: Theme.of(context).textTheme.headlineSmall,
            ),
            Text('${card.setName} · #${card.collectorNumber}'),
            const SizedBox(height: 8),
            CardTags(card: card),
            _CardText(card: card),
            const SizedBox(height: 12),
            _LegalityPanel(card: card),
            const SizedBox(height: 16),
            _PriceTable(price: price),
            if (scope.prices.updatedAt != null)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                  'Prix Cardmarket du ${_date(scope.prices.updatedAt!)}',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ),
            const SizedBox(height: 16),
            QuickAddPanel(card: card),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                TextButton.icon(
                  icon: const Icon(Icons.tune),
                  label: const Text('Ajouter avec état et langue'),
                  onPressed: () => _addDialog(context),
                ),
                OutlinedButton.icon(
                  icon: Icon(wished ? Icons.favorite : Icons.favorite_border),
                  label: Text(wished ? 'Dans la wishlist' : 'Wishlist'),
                  onPressed: () => scope.collection.toggleWish(card.id),
                ),
                TextButton.icon(
                  icon: const Icon(Icons.open_in_new),
                  label: const Text('Voir les offres en direct'),
                  onPressed: () => launchUrl(_liveOffersUrl(price)),
                ),
              ],
            ),
            const SizedBox(height: 24),
            _PriceEvolution(card: card, price: price),
            const SizedBox(height: 8),
          ],
        );
      },
    );

    return Scaffold(
      appBar: AppBar(),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: wide
            ? Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  image,
                  const SizedBox(width: 32),
                  Expanded(child: details),
                ],
              )
            : Column(children: [image, const SizedBox(height: 16), details]),
      ),
    );
  }

  Uri _liveOffersUrl(CardPrice? price) {
    final id = price?.cardmarketId;
    return id != null
        ? Uri.parse(
            'https://www.cardmarket.com/fr/Lorcana/Products?idProduct=$id',
          )
        : _cardmarketSearchUrl;
  }

  static String _date(DateTime d) =>
      '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';

  Future<void> _addDialog(BuildContext context) async {
    final store = AppScope.of(context).collection;
    var foil = false;
    var condition = CardCondition.nearMint;
    var language = 'FR';
    var quantity = 1;
    await showDialog<void>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setState) => AlertDialog(
          title: const Text('Ajouter à la collection'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              SwitchListTile(
                title: const Text('Foil'),
                value: foil,
                onChanged: (v) => setState(() => foil = v),
              ),
              DropdownButtonFormField<CardCondition>(
                initialValue: condition,
                decoration: const InputDecoration(labelText: 'État'),
                items: [
                  for (final c in CardCondition.values)
                    DropdownMenuItem(value: c, child: Text(c.label)),
                ],
                onChanged: (v) => setState(() => condition = v!),
              ),
              DropdownButtonFormField<String>(
                initialValue: language,
                decoration: const InputDecoration(labelText: 'Langue'),
                items: [
                  for (final l in ['FR', 'EN', 'DE', 'IT', 'ES', 'JA', 'ZH'])
                    DropdownMenuItem(value: l, child: Text(l)),
                ],
                onChanged: (v) => setState(() => language = v!),
              ),
              Row(
                children: [
                  const Text('Quantité'),
                  const Spacer(),
                  IconButton(
                    icon: const Icon(Icons.remove),
                    onPressed: quantity > 1
                        ? () => setState(() => quantity--)
                        : null,
                  ),
                  Text('$quantity'),
                  IconButton(
                    icon: const Icon(Icons.add),
                    onPressed: () => setState(() => quantity++),
                  ),
                ],
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Annuler'),
            ),
            FilledButton(
              onPressed: () {
                store.add(
                  CollectionEntry(
                    cardId: card.id,
                    foil: foil,
                    condition: condition,
                    language: language,
                    quantity: quantity,
                  ),
                );
                Navigator.pop(context);
              },
              child: const Text('Ajouter'),
            ),
          ],
        ),
      ),
    );
  }
}

class _PriceTable extends StatelessWidget {
  const _PriceTable({required this.price});

  final CardPrice? price;

  @override
  Widget build(BuildContext context) {
    final p = price;
    final rows = <(String, double?)>[
      ('Tendance', p?.trend),
      ('Prix le plus bas', p?.low),
      ('Moyenne 1 jour', p?.avg1),
      ('Moyenne 7 jours', p?.avg7),
      ('Moyenne 30 jours', p?.avg30),
    ];
    final foilRows = <(String, double?)>[
      ('Tendance', p?.trendFoil),
      ('Prix le plus bas', p?.lowFoil),
    ];
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          children: [
            Align(
              alignment: Alignment.centerLeft,
              child: Text(
                'Normal',
                style: Theme.of(context).textTheme.titleSmall,
              ),
            ),
            for (final (label, value) in rows)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 2),
                child: Row(
                  children: [
                    Text(label),
                    const Spacer(),
                    Text(
                      euros(value),
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                  ],
                ),
              ),
            const Divider(height: 20),
            Align(
              alignment: Alignment.centerLeft,
              child: FoilText(
                '✦ Foil',
                style: Theme.of(context).textTheme.titleSmall
                    ?.copyWith(fontWeight: FontWeight.w700),
              ),
            ),
            for (final (label, value) in foilRows)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 2),
                child: Row(
                  children: [
                    Text(label),
                    const Spacer(),
                    Text(
                      euros(value),
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Points approximatifs à partir des moyennes Cardmarket du jour.
List<PricePoint> recentTrendPoints(CardPrice? p, DateTime? updatedAt) {
  if (p == null) return const [];
  final today = updatedAt ?? DateTime.now();
  return [
    if (p.avg30 != null)
      PricePoint(today.subtract(const Duration(days: 30)), p.avg30!),
    if (p.avg7 != null)
      PricePoint(today.subtract(const Duration(days: 7)), p.avg7!),
    if (p.avg1 != null)
      PricePoint(today.subtract(const Duration(days: 1)), p.avg1!),
    if (p.trend != null) PricePoint(today, p.trend!),
  ];
}

enum _Period { month, quarter, all }

/// Graphique d'évolution du prix, avec choix normal/foil et de la période.
class _PriceEvolution extends StatefulWidget {
  const _PriceEvolution({required this.card, required this.price});

  final LorcanaCard card;
  final CardPrice? price;

  @override
  State<_PriceEvolution> createState() => _PriceEvolutionState();
}

class _PriceEvolutionState extends State<_PriceEvolution> {
  bool _foil = false;
  _Period _period = _Period.month;
  Future<List<PricePoint>>? _history;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _history ??= AppScope.of(context).prices
        .history(widget.card.setCode, widget.card.id);
  }

  @override
  Widget build(BuildContext context) {
    final prices = AppScope.of(context).prices;
    final theme = Theme.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 12, 16, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              spacing: 12,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              alignment: WrapAlignment.spaceBetween,
              children: [
                Text('Évolution du prix', style: theme.textTheme.titleMedium),
                Wrap(
                  spacing: 12,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    SegmentedButton<_Period>(
                      showSelectedIcon: false,
                      segments: const [
                        ButtonSegment(
                          value: _Period.month,
                          label: Text('30 j'),
                        ),
                        ButtonSegment(
                          value: _Period.quarter,
                          label: Text('90 j'),
                        ),
                        ButtonSegment(value: _Period.all, label: Text('Tout')),
                      ],
                      selected: {_period},
                      onSelectionChanged: (v) =>
                          setState(() => _period = v.first),
                    ),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Text('Foil'),
                        const SizedBox(width: 6),
                        Switch(
                          value: _foil,
                          onChanged: (v) => setState(() => _foil = v),
                        ),
                      ],
                    ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 12),
            FutureBuilder<List<PricePoint>>(
              future: _history,
              builder: (context, snap) {
                if (snap.connectionState != ConnectionState.done) {
                  return const SizedBox(
                    height: 240,
                    child: Center(child: CircularProgressIndicator()),
                  );
                }
                final history = snap.data ?? const [];
                final useAverages = history.length < 7;
                var points = useAverages
                    ? (_foil
                          ? const <PricePoint>[]
                          : recentTrendPoints(widget.price, prices.updatedAt))
                    : [
                        for (final p in history)
                          if (!_foil)
                            p
                          else if (p.trendFoil != null)
                            PricePoint(p.date, p.trendFoil!),
                      ];
                if (!useAverages && _period != _Period.all) {
                  final days = _period == _Period.month ? 30 : 90;
                  final from = points.isEmpty
                      ? DateTime.now()
                      : points.last.date.subtract(Duration(days: days));
                  points = points.where((p) => !p.date.isBefore(from)).toList();
                }
                if (points.length < 2) {
                  return SizedBox(
                    height: 120,
                    child: Center(
                      child: Text(
                        _foil
                            ? "L'historique foil se construit jour après jour. Reviens dans quelques jours."
                            : 'Pas encore de données de prix pour cette carte.',
                        textAlign: TextAlign.center,
                      ),
                    ),
                  );
                }
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SizedBox(height: 240, child: _HistoryChart(points: points)),
                    const SizedBox(height: 8),
                    Text(
                      useAverages
                          ? "Moyennes Cardmarket sur 30 jours, 7 jours, 1 jour, puis tendance du jour. "
                                "La courbe jour par jour se remplit chaque matin."
                          : 'Prix tendance Cardmarket, un point par jour.',
                      style: theme.textTheme.bodySmall,
                    ),
                  ],
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _HistoryChart extends StatelessWidget {
  const _HistoryChart({required this.points});

  final List<PricePoint> points;

  static String _dmy(DateTime d) =>
      '${d.day.toString().padLeft(2, '0')}.${d.month.toString().padLeft(2, '0')}.${d.year}';

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final line = scheme.onSurface;
    final start = points.first.date;
    double x(PricePoint p) => p.date.difference(start).inHours / 24;
    DateTime dateAt(double v) => start.add(Duration(hours: (v * 24).round()));
    final span = x(points.last);
    final maxY = points.map((p) => p.trend).reduce((a, b) => a > b ? a : b);
    final textStyle = Theme.of(context).textTheme.bodySmall;
    final grid = scheme.outlineVariant.withValues(alpha: 0.5);
    return LineChart(
      LineChartData(
        minY: 0,
        maxY: maxY * 1.15,
        gridData: FlGridData(
          show: true,
          verticalInterval: span <= 0 ? 1 : span / 5,
          getDrawingHorizontalLine: (_) => FlLine(color: grid, strokeWidth: 1),
          getDrawingVerticalLine: (_) => FlLine(color: grid, strokeWidth: 1),
        ),
        borderData: FlBorderData(show: false),
        titlesData: FlTitlesData(
          topTitles: const AxisTitles(
            sideTitles: SideTitles(showTitles: false),
          ),
          rightTitles: const AxisTitles(
            sideTitles: SideTitles(showTitles: false),
          ),
          bottomTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 52,
              interval: span <= 0 ? 1 : span / 5,
              getTitlesWidget: (value, meta) => SideTitleWidget(
                meta: meta,
                angle: -0.8,
                child: Text(_dmy(dateAt(value)), style: textStyle),
              ),
            ),
          ),
          leftTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 60,
              getTitlesWidget: (value, meta) => SideTitleWidget(
                meta: meta,
                child: Text(euros(value), style: textStyle),
              ),
            ),
          ),
        ),
        lineTouchData: LineTouchData(
          touchTooltipData: LineTouchTooltipData(
            getTooltipColor: (_) => scheme.inverseSurface,
            getTooltipItems: (spots) => [
              for (final s in spots)
                LineTooltipItem(
                  '${_dmy(dateAt(s.x))}\n${euros(s.y)}',
                  TextStyle(
                    color: scheme.onInverseSurface,
                    fontWeight: FontWeight.w600,
                  ),
                ),
            ],
          ),
        ),
        lineBarsData: [
          LineChartBarData(
            spots: [for (final p in points) FlSpot(x(p), p.trend)],
            color: line,
            barWidth: 2.5,
            dotData: FlDotData(
              show: points.length <= 120,
              getDotPainter: (_, _, _, _) =>
                  FlDotCirclePainter(radius: 3.5, color: line, strokeWidth: 0),
            ),
          ),
        ],
      ),
    );
  }
}

/// Image de la carte avec le choix Normal / Foil (reflet holographique).
class _FoilToggleImage extends StatefulWidget {
  const _FoilToggleImage({required this.card});

  final LorcanaCard card;

  @override
  State<_FoilToggleImage> createState() => _FoilToggleImageState();
}

class _FoilToggleImageState extends State<_FoilToggleImage> {
  bool _foil = false;

  @override
  Widget build(BuildContext context) {
    final card = widget.card;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        FoilShimmer(
          enabled: _foil,
          child: CardImage(
            url: card.imageLarge ?? card.imageNormal,
            radius: 14,
          ),
        ),
        const SizedBox(height: 10),
        SegmentedButton<bool>(
          showSelectedIcon: false,
          segments: const [
            ButtonSegment(value: false, label: Text('Normal')),
            ButtonSegment(
              value: true,
              icon: Icon(Icons.auto_awesome, size: 16),
              label: Text('Foil'),
            ),
          ],
          selected: {_foil},
          onSelectionChanged: (s) => setState(() => _foil = s.first),
        ),
      ],
    );
  }
}

/// Légalité de la carte en Construit Core et en Infinity.
class _LegalityPanel extends StatefulWidget {
  const _LegalityPanel({required this.card});

  final LorcanaCard card;

  @override
  State<_LegalityPanel> createState() => _LegalityPanelState();
}

class _LegalityPanelState extends State<_LegalityPanel> {
  late final Future<List<LorcanaCard>> _all = AppScope.of(context).api
      .allCards();

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<LorcanaCard>>(
      future: _all,
      builder: (context, snap) {
        final rules = FormatRules(snap.data ?? [widget.card]);
        return Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final (format, label) in const [
              (DeckFormat.core, 'Construit Core'),
              (DeckFormat.infinity, 'Infinity'),
            ])
              _LegalityChip(
                label: label,
                status: rules.status(widget.card, format),
              ),
          ],
        );
      },
    );
  }
}

class _LegalityChip extends StatelessWidget {
  const _LegalityChip({required this.label, required this.status});

  final String label;
  final Legality status;

  @override
  Widget build(BuildContext context) {
    final (color, icon) = switch (status) {
      Legality.legal => (const Color(0xFF4CC38A), Icons.check_circle),
      Legality.notLegal => (Colors.white54, Icons.remove_circle_outline),
      Legality.banned => (const Color(0xFFFF6B6B), Icons.block),
    };
    final text = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: color.withValues(alpha: 0.6)),
        color: color.withValues(alpha: 0.08),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 18, color: color),
          const SizedBox(width: 6),
          Text(label, style: text.labelMedium),
          const SizedBox(width: 6),
          Text(
            status.label,
            style: text.labelMedium?.copyWith(
              color: color,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

/// Effet de la carte, en français quand le fichier du jour l'a, sinon en
/// anglais. Le texte français vient de la liste complète des cartes.
class _CardText extends StatelessWidget {
  const _CardText({required this.card});

  final LorcanaCard card;

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<LorcanaCard>>(
      future: AppScope.of(context).api.allCards(),
      builder: (context, snap) {
        var fr = card.textFr;
        var nameFr = card.fullNameFr;
        if (fr == null && snap.hasData) {
          for (final c in snap.data!) {
            if (c.id == card.id) {
              fr = c.textFr;
              nameFr = c.fullNameFr;
              break;
            }
          }
        }
        final text = (fr != null && fr.trim().isNotEmpty) ? fr : card.text;
        if (text == null || text.trim().isEmpty) {
          if (nameFr == null) return const SizedBox.shrink();
        }
        final theme = Theme.of(context);
        return Padding(
          padding: const EdgeInsets.only(top: 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (nameFr != null && nameFr != card.fullName)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Text(
                    nameFr,
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontStyle: FontStyle.italic,
                    ),
                  ),
                ),
              if (text != null && text.trim().isNotEmpty)
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: theme.colorScheme.surfaceContainerHighest,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    text.trim(),
                    style: theme.textTheme.bodyMedium?.copyWith(height: 1.4),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}
