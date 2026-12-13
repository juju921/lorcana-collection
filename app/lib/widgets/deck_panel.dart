import 'package:material_ui/material_ui.dart';

import '../app_scope.dart';
import '../format.dart';
import '../models/deck.dart';
import '../models/deck_doctor.dart';
import '../models/lorcana_card.dart';
import '../screens/offline_coach_screen.dart';
import 'filter_panel.dart';

/// Résumé et contenu d'un deck, mis à jour en direct pendant la construction.
class DeckPanel extends StatelessWidget {
  const DeckPanel({
    super.key,
    required this.deck,
    required this.byId,
    required this.rules,
    required this.onOpenDetails,
    this.scrollController,
  });

  final Deck deck;
  final Map<String, LorcanaCard> byId;
  final FormatRules rules;
  final VoidCallback onOpenDetails;
  final ScrollController? scrollController;

  /// Le conseil du coach le plus utile, hors règles déjà affichées au-dessus.
  String? _coachHint(DeckCheck check) {
    if (deck.cards.isEmpty) return null;
    final report = analyzeDeck(deck, byId, null);
    final advice = report.advice.where((a) => a.level != AdviceLevel.blocking).firstOrNull;
    return advice == null ? null : '${advice.title}${advice.level == AdviceLevel.strength ? ' ✓' : ''}';
  }

  @override
  Widget build(BuildContext context) {
    final scope = AppScope.of(context);
    final theme = Theme.of(context);
    final check = DeckCheck.of(deck, byId, rules);
    final rows = [
      for (final e in deck.cards.entries)
        if (byId[e.key] != null) (byId[e.key]!, e.value),
    ]..sort((a, b) {
        final d = (a.$1.cost ?? 0) - (b.$1.cost ?? 0);
        return d != 0 ? d : a.$1.fullName.compareTo(b.$1.fullName);
      });
    var value = 0.0;
    for (final (c, q) in rows) {
      value += (scope.prices.priceOf(c.id)?.trend ?? 0) * q;
    }
    final progress = (check.size / deckMinCards).clamp(0.0, 1.0);

    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Expanded(
              child: Text(deck.name,
                  style: theme.textTheme.titleMedium,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis),
            ),
            for (final ink in check.inks)
              Padding(
                padding: const EdgeInsets.only(left: 4),
                child: Tooltip(
                  message: inkLabels[ink] ?? ink,
                  child: CircleAvatar(radius: 7, backgroundColor: inkColors[ink]),
                ),
              ),
          ]),
          const SizedBox(height: 8),
          Row(children: [
            Text('${check.size} / $deckMinCards cartes',
                style: theme.textTheme.titleSmall),
            const Spacer(),
            Text(euros(value), style: theme.textTheme.titleSmall),
          ]),
          const SizedBox(height: 6),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: progress,
              minHeight: 8,
              color: check.valid ? Colors.green : theme.colorScheme.primary,
            ),
          ),
          const SizedBox(height: 6),
          Row(children: [
            Icon(check.valid ? Icons.check_circle : Icons.info_outline,
                size: 16, color: check.valid ? Colors.green : Colors.orange),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                check.valid
                    ? 'Deck valide en ${deck.format.label}'
                    : check.problems.first,
                style: theme.textTheme.bodySmall,
              ),
            ),
          ]),
          if (_coachHint(check) case final hint?)
            InkWell(
              borderRadius: BorderRadius.circular(6),
              onTap: () => Navigator.of(context).push(MaterialPageRoute(
                builder: (_) => OfflineCoachScreen(deckId: deck.id, tab: OfflineCoachTab.deck),
              )),
              child: Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Row(children: [
                  const Icon(Icons.school_outlined, size: 16),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text('Coach : $hint',
                        style: theme.textTheme.bodySmall, maxLines: 2, overflow: TextOverflow.ellipsis),
                  ),
                  const Icon(Icons.chevron_right, size: 16),
                ]),
              ),
            ),
        ]),
      ),
      const Divider(height: 1),
      Expanded(
        child: rows.isEmpty
            ? const Center(
                child: Padding(
                  padding: EdgeInsets.all(24),
                  child: Text(
                    'Ton deck est vide.\nTouche une carte du catalogue pour l\'ajouter.',
                    textAlign: TextAlign.center,
                  ),
                ),
              )
            : ListView.builder(
                controller: scrollController,
                itemCount: rows.length,
                itemBuilder: (context, i) {
                  final (card, qty) = rows[i];
                  final illegal = check.illegal.contains(card);
                  return ListTile(
                    dense: true,
                    visualDensity: VisualDensity.compact,
                    leading: CircleAvatar(
                      radius: 13,
                      backgroundColor: inkColors[card.allInks.firstOrNull] ?? Colors.grey,
                      child: Text('${card.cost ?? '-'}',
                          style: const TextStyle(
                              color: Colors.black, fontWeight: FontWeight.bold, fontSize: 12)),
                    ),
                    title: Text(card.fullName, maxLines: 1, overflow: TextOverflow.ellipsis),
                    subtitle: illegal ? const Text('Non autorisée dans ce format') : null,
                    trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                      IconButton(
                        tooltip: 'Retirer un exemplaire',
                        icon: const Icon(Icons.remove),
                        onPressed: () => scope.decks.setQuantity(deck, card.id, qty - 1),
                      ),
                      SizedBox(
                        width: 22,
                        child: Text('$qty',
                            textAlign: TextAlign.center,
                            style: theme.textTheme.titleSmall),
                      ),
                      IconButton(
                        tooltip: 'Ajouter un exemplaire',
                        icon: const Icon(Icons.add),
                        onPressed: qty >= deckMaxCopies
                            ? null
                            : () => scope.decks.setQuantity(deck, card.id, qty + 1),
                      ),
                    ]),
                  );
                },
              ),
      ),
      const Divider(height: 1),
      Padding(
        padding: const EdgeInsets.all(12),
        child: OutlinedButton.icon(
          icon: const Icon(Icons.bar_chart),
          label: const Text('Statistiques, import et export'),
          onPressed: onOpenDetails,
        ),
      ),
    ]);
  }
}
