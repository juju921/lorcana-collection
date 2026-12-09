import 'package:fl_chart/fl_chart.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../app_scope.dart';
import '../format.dart';
import '../models/card_price.dart';
import '../models/collection_entry.dart';
import '../models/lorcana_card.dart';
import '../widgets/card_image.dart';

class CardDetailScreen extends StatelessWidget {
  const CardDetailScreen({super.key, required this.card});

  final LorcanaCard card;

  /// Recherche de la carte sur Cardmarket, quand on ne connaît pas son id.
  Uri get _cardmarketSearchUrl => Uri.https('www.cardmarket.com',
      '/fr/Lorcana/Products/Search', {'searchString': card.fullName});

  @override
  Widget build(BuildContext context) {
    final scope = AppScope.of(context);
    final wide = MediaQuery.sizeOf(context).width > 800;
    final image = ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 360),
      child: CardImage(url: card.imageLarge ?? card.imageNormal, radius: 14),
    );
    final details = ListenableBuilder(
      listenable: Listenable.merge([scope.prices, scope.collection]),
      builder: (context, _) {
        final price = scope.prices.priceOf(card.id);
        final wished = scope.collection.isWished(card.id);
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(card.fullName,
                style: Theme.of(context).textTheme.headlineSmall),
            Text('${card.setName} · #${card.collectorNumber} · ${card.rarity}'),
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
            Wrap(spacing: 8, runSpacing: 8, children: [
              FilledButton.icon(
                icon: const Icon(Icons.add),
                label: Text(
                    'Ajouter (${scope.collection.quantityOf(card.id)} possédée(s))'),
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
            ]),
            const SizedBox(height: 24),
            Text('Historique du prix tendance',
                style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 8),
            SizedBox(
              height: 200,
              child: FutureBuilder<List<PricePoint>>(
                future: scope.prices.history(card.setCode, card.id),
                builder: (context, snap) {
                  final points = snap.data ?? const [];
                  if (points.length < 2) {
                    return const Center(
                        child: Text("Pas encore assez d'historique"));
                  }
                  return _HistoryChart(points: points);
                },
              ),
            ),
            if (card.text != null) ...[
              const SizedBox(height: 24),
              Text(card.text!),
            ],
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
            'https://www.cardmarket.com/fr/Lorcana/Products?idProduct=$id')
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
          content: Column(mainAxisSize: MainAxisSize.min, children: [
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
            Row(children: [
              const Text('Quantité'),
              const Spacer(),
              IconButton(
                icon: const Icon(Icons.remove),
                onPressed: quantity > 1 ? () => setState(() => quantity--) : null,
              ),
              Text('$quantity'),
              IconButton(
                icon: const Icon(Icons.add),
                onPressed: () => setState(() => quantity++),
              ),
            ]),
          ]),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Annuler'),
            ),
            FilledButton(
              onPressed: () {
                store.add(CollectionEntry(
                  cardId: card.id,
                  foil: foil,
                  condition: condition,
                  language: language,
                  quantity: quantity,
                ));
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
      ('Tendance foil', p?.trendFoil),
    ];
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(children: [
          for (final (label, value) in rows)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 2),
              child: Row(children: [
                Text(label),
                const Spacer(),
                Text(euros(value),
                    style: const TextStyle(fontWeight: FontWeight.w600)),
              ]),
            ),
        ]),
      ),
    );
  }
}

class _HistoryChart extends StatelessWidget {
  const _HistoryChart({required this.points});

  final List<PricePoint> points;

  @override
  Widget build(BuildContext context) {
    final color = Theme.of(context).colorScheme.primary;
    final start = points.first.date;
    return LineChart(LineChartData(
      gridData: const FlGridData(show: false),
      borderData: FlBorderData(show: false),
      titlesData: const FlTitlesData(
        topTitles: AxisTitles(sideTitles: SideTitles(showTitles: false)),
        rightTitles: AxisTitles(sideTitles: SideTitles(showTitles: false)),
        bottomTitles: AxisTitles(sideTitles: SideTitles(showTitles: false)),
        leftTitles: AxisTitles(
          sideTitles: SideTitles(showTitles: true, reservedSize: 44),
        ),
      ),
      lineBarsData: [
        LineChartBarData(
          spots: [
            for (final p in points)
              FlSpot(p.date.difference(start).inDays.toDouble(), p.trend),
          ],
          color: color,
          barWidth: 2,
          dotData: const FlDotData(show: false),
          belowBarData:
              BarAreaData(show: true, color: color.withValues(alpha: 0.15)),
        ),
      ],
    ));
  }
}
