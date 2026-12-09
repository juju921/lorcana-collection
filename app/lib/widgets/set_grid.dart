import 'package:material_ui/material_ui.dart';

import '../app_scope.dart';
import '../models/lorcana_card.dart';
import '../theme.dart';
import '../screens/catalog_screen.dart';

/// Résumé d'un set pour la grille de l'accueil.
class SetSummary {
  final LorcanaSet set;
  final List<LorcanaCard> cards;
  final LorcanaCard? cover;

  const SetSummary(this.set, this.cards, this.cover);

  /// Les sets principaux ont un numéro (1, 2, … 14) ; les autres sont des
  /// promos ou des éditions spéciales.
  bool get isMain => int.tryParse(set.code) != null;
}

/// Regroupe les cartes par set, du plus récent au plus ancien. L'image d'un
/// set est sa carte la plus chère (souvent une Enchantée, la plus belle).
List<SetSummary> summarizeSets(
  List<LorcanaCard> cards, {
  double? Function(String cardId)? priceOf,
}) {
  final bySet = <String, List<LorcanaCard>>{};
  for (final c in cards) {
    bySet.putIfAbsent(c.setCode, () => []).add(c);
  }
  final out = <SetSummary>[];
  bySet.forEach((code, list) {
    final first = list.first;
    LorcanaCard? cover;
    var best = -1.0;
    for (final c in list) {
      if (c.imageNormal == null) continue;
      final p = priceOf?.call(c.id) ?? 0;
      if (p > best) {
        best = p;
        cover = c;
      }
    }
    out.add(
      SetSummary(
        LorcanaSet(
          code: code,
          name: first.setName,
          releasedAt: first.setReleasedAt,
        ),
        list,
        cover,
      ),
    );
  });
  int number(SetSummary s) => int.tryParse(s.set.code) ?? -1;
  out.sort((a, b) {
    final byDate = (b.set.releasedAt ?? DateTime(0)).compareTo(
      a.set.releasedAt ?? DateTime(0),
    );
    return byDate != 0 ? byDate : number(b).compareTo(number(a));
  });
  return out;
}

/// Les sets en deux colonnes, avec leur image et la progression de la
/// collection. Un appui ouvre le catalogue filtré sur le set.
class SetGrid extends StatefulWidget {
  const SetGrid({super.key, required this.cards});

  final List<LorcanaCard> cards;

  @override
  State<SetGrid> createState() => _SetGridState();
}

class _SetGridState extends State<SetGrid> {
  bool _showSpecial = false;

  @override
  Widget build(BuildContext context) {
    final scope = AppScope.of(context);
    final all = summarizeSets(
      widget.cards,
      priceOf: (id) => scope.prices.priceOf(id)?.trend,
    );
    final main = all.where((s) => s.isMain).toList();
    final special = all.where((s) => !s.isMain).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _grid(main),
        if (special.isNotEmpty) ...[
          const SizedBox(height: 12),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: () => setState(() => _showSpecial = !_showSpecial),
              icon: Icon(_showSpecial ? Icons.expand_less : Icons.expand_more),
              label: Text(
                _showSpecial
                    ? 'Masquer les promos et éditions spéciales'
                    : 'Voir les promos et éditions spéciales (${special.length})',
              ),
            ),
          ),
          if (_showSpecial) ...[const SizedBox(height: 8), _grid(special)],
        ],
      ],
    );
  }

  Widget _grid(List<SetSummary> sets) => LayoutBuilder(
    builder: (context, box) {
      const gap = 12.0;
      final w = (box.maxWidth - gap) / 2;
      return Wrap(
        spacing: gap,
        runSpacing: gap,
        children: [
          for (final s in sets)
            SizedBox(
              width: w,
              child: _SetTile(summary: s),
            ),
        ],
      );
    },
  );
}

class _SetTile extends StatelessWidget {
  const _SetTile({required this.summary});

  final SetSummary summary;

  @override
  Widget build(BuildContext context) {
    final scope = AppScope.of(context);
    final text = Theme.of(context).textTheme;
    final total = summary.cards.length;
    final owned = summary.cards
        .where((c) => scope.collection.quantityOf(c.id) > 0)
        .length;
    final compact = MediaQuery.sizeOf(context).width < 600;
    final placeholder = Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF2A2F55), Color(0xFF3A2C1A)],
        ),
      ),
      child: const Center(
        child: Icon(Icons.auto_awesome, color: AppTheme.gold, size: 32),
      ),
    );
    final url = summary.cover?.imageNormal;
    return Card(
      margin: EdgeInsets.zero,
      child: InkWell(
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => CatalogScreen(initialSet: summary.set),
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            AspectRatio(
              aspectRatio: compact ? 4 / 3 : 16 / 9,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  if (url == null)
                    placeholder
                  else
                    // On cadre le haut de la carte, là où se trouve l'illustration.
                    Image.network(
                      url,
                      fit: BoxFit.cover,
                      alignment: const Alignment(0, -0.55),
                      webHtmlElementStrategy: WebHtmlElementStrategy.fallback,
                      errorBuilder: (_, _, _) => placeholder,
                    ),
                  const DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        stops: [0.45, 1],
                        colors: [Colors.transparent, Color(0xE614172B)],
                      ),
                    ),
                  ),
                  Positioned(
                    top: 8,
                    left: 8,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: AppTheme.night.withValues(alpha: 0.85),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                          color: AppTheme.gold.withValues(alpha: 0.5),
                        ),
                      ),
                      child: Text(
                        summary.isMain
                            ? 'Set ${summary.set.code}'
                            : summary.set.code,
                        style: text.labelSmall?.copyWith(
                          color: AppTheme.gold,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    left: 12,
                    right: 12,
                    bottom: 10,
                    child: Text(
                      summary.set.name,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: (compact ? text.titleSmall : text.titleMedium)
                          ?.copyWith(fontWeight: FontWeight.w700, height: 1.15),
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '$owned / $total cartes',
                    style: text.bodySmall?.copyWith(color: Colors.white70),
                  ),
                  const SizedBox(height: 6),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(4),
                    child: LinearProgressIndicator(
                      value: total == 0 ? 0 : owned / total,
                      minHeight: 5,
                      color: AppTheme.gold,
                      backgroundColor: Colors.white12,
                      semanticsLabel: 'Progression du set',
                    ),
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
