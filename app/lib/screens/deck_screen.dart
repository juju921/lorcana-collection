import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../app_scope.dart';
import '../format.dart';
import '../models/card_filter.dart';
import '../models/deck.dart';
import '../models/lorcana_card.dart';
import '../widgets/filter_panel.dart';
import 'card_detail_screen.dart';
import 'coach_screen.dart';
import 'deck_builder_screen.dart';
import 'decks_screen.dart';
import 'offline_coach_screen.dart';

class DeckScreen extends StatefulWidget {
  const DeckScreen({super.key, required this.deckId});

  final String deckId;

  @override
  State<DeckScreen> createState() => _DeckScreenState();
}

enum _Menu { edit, export, import, toDuels, fromDuels, delete }

class _DeckScreenState extends State<DeckScreen> {
  Future<List<LorcanaCard>>? _cards;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _cards ??= AppScope.of(context).api.allCards();
  }

  void _snack(String text) => ScaffoldMessenger.of(context)
      .showSnackBar(SnackBar(content: Text(text)));

  Future<void> _menu(_Menu action, Deck deck, List<LorcanaCard> all) async {
    final store = AppScope.of(context).decks;
    final byId = {for (final c in all) c.id: c};
    switch (action) {
      case _Menu.edit:
        final r = await showDeckDialog(context, name: deck.name, format: deck.format);
        if (r != null) {
          store.update(deck, (d) {
            d.name = r.name;
            d.format = r.format;
          });
        }
      case _Menu.export:
        await Clipboard.setData(ClipboardData(text: exportDeck(deck, byId)));
        _snack('Liste copiée dans le presse-papiers.');
      case _Menu.toDuels:
        await Clipboard.setData(ClipboardData(text: exportDeck(deck, byId)));
        _snack('Liste copiée. Sur duels.ink, ouvre le Deck Builder, '
            'choisis « Import » et colle la liste.');
        await launchUrl(Uri.parse(duelsInkUrl), mode: LaunchMode.externalApplication);
      case _Menu.import || _Menu.fromDuels:
        final text = await _askImport(fromDuels: action == _Menu.fromDuels);
        if (text == null || text.trim().isEmpty) return;
        final (cards, unknown) = parseDeckList(text, all);
        store.update(deck, (d) {
          d.cards
            ..clear()
            ..addAll(cards);
        });
        _snack(unknown.isEmpty
            ? '${cards.length} cartes différentes importées.'
            : '${unknown.length} ligne(s) non reconnue(s) : ${unknown.take(3).join(' ; ')}');
      case _Menu.delete:
        final ok = await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
            title: const Text('Supprimer ce deck ?'),
            content: Text('« ${deck.name} » sera supprimé sur tous tes appareils.'),
            actions: [
              TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Annuler')),
              FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Supprimer')),
            ],
          ),
        );
        if (ok == true && mounted) {
          store.delete(deck);
          Navigator.pop(context);
        }
    }
  }

  Future<String?> _askImport({bool fromDuels = false}) {
    final controller = TextEditingController();
    return showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(fromDuels ? 'Importer depuis duels.ink' : 'Importer une liste'),
        content: SizedBox(
          width: 480,
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Text(fromDuels
                ? 'Sur duels.ink, ouvre ton deck dans le Deck Builder et copie sa liste '
                    '(Export), puis colle-la ici. Elle remplace le contenu actuel du deck.'
                : 'Colle une liste au format « 4 Elsa - Snow Queen », une carte par ligne. '
                    'Elle remplace le contenu actuel du deck.'),
            if (fromDuels)
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  icon: const Icon(Icons.open_in_new, size: 18),
                  label: const Text('Ouvrir duels.ink'),
                  onPressed: () => launchUrl(Uri.parse(duelsInkUrl),
                      mode: LaunchMode.externalApplication),
                ),
              ),
            const SizedBox(height: 12),
            TextField(
              controller: controller,
              maxLines: 12,
              minLines: 6,
              decoration: const InputDecoration(border: OutlineInputBorder()),
            ),
          ]),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Annuler')),
          FilledButton(onPressed: () => Navigator.pop(context, controller.text), child: const Text('Importer')),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final scope = AppScope.of(context);
    return FutureBuilder<List<LorcanaCard>>(
      future: _cards,
      builder: (context, snap) {
        final all = snap.data;
        return ListenableBuilder(
          listenable: Listenable.merge([scope.decks, scope.prices, scope.collection]),
          builder: (context, _) {
            final deck = scope.decks.byId(widget.deckId);
            if (deck == null) {
              return Scaffold(appBar: AppBar(), body: const Center(child: Text('Deck introuvable')));
            }
            return Scaffold(
              appBar: AppBar(
                title: Text(deck.name),
                actions: [
                  IconButton(
                    tooltip: 'Coach : analyse du deck, matchups et mulligan (hors ligne)',
                    icon: const Icon(Icons.school_outlined),
                    onPressed: () => Navigator.of(context).push(MaterialPageRoute(
                      builder: (_) => OfflineCoachScreen(deckId: deck.id, tab: OfflineCoachTab.deck),
                    )),
                  ),
                  IconButton(
                    tooltip: 'Coach IA : matchups et mulligan',
                    icon: const Icon(Icons.psychology_alt),
                    onPressed: () => Navigator.of(context).push(MaterialPageRoute(
                      builder: (_) => CoachScreen(deckId: deck.id),
                    )),
                  ),
                  if (all != null)
                    PopupMenuButton<_Menu>(
                      onSelected: (a) => _menu(a, deck, all),
                      itemBuilder: (_) => const [
                        PopupMenuItem(value: _Menu.edit, child: Text('Renommer ou changer de format')),
                        PopupMenuItem(value: _Menu.export, child: Text('Copier la liste')),
                        PopupMenuItem(value: _Menu.import, child: Text('Importer une liste')),
                        PopupMenuDivider(),
                        PopupMenuItem(value: _Menu.toDuels, child: Text('Exporter vers duels.ink')),
                        PopupMenuItem(value: _Menu.fromDuels, child: Text('Importer depuis duels.ink')),
                        PopupMenuDivider(),
                        PopupMenuItem(value: _Menu.delete, child: Text('Supprimer le deck')),
                      ],
                    ),
                ],
              ),
              floatingActionButton: all == null
                  ? null
                  : FloatingActionButton.extended(
                      icon: const Icon(Icons.add),
                      label: const Text('Modifier les cartes'),
                      onPressed: () => Navigator.of(context).push(MaterialPageRoute(
                        builder: (_) => DeckBuilderScreen(deckId: deck.id),
                      )),
                    ),
              body: all == null
                  ? const Center(child: CircularProgressIndicator())
                  : _DeckBody(deck: deck, all: all),
            );
          },
        );
      },
    );
  }
}

class _DeckBody extends StatelessWidget {
  const _DeckBody({required this.deck, required this.all});

  final Deck deck;
  final List<LorcanaCard> all;

  @override
  Widget build(BuildContext context) {
    final scope = AppScope.of(context);
    final theme = Theme.of(context);
    final byId = {for (final c in all) c.id: c};
    final check = DeckCheck.of(deck, byId, FormatRules(all));

    // Cartes possédées par nom complet (toutes impressions confondues).
    final ownedByName = <String, int>{};
    for (final e in scope.collection.entries) {
      final c = byId[e.cardId];
      if (c != null) ownedByName[c.fullName] = (ownedByName[c.fullName] ?? 0) + e.quantity;
    }

    final rows = [
      for (final e in deck.cards.entries)
        if (byId[e.key] != null) (byId[e.key]!, e.value),
    ]..sort((a, b) {
        final d = (a.$1.cost ?? 0) - (b.$1.cost ?? 0);
        return d != 0 ? d : a.$1.fullName.compareTo(b.$1.fullName);
      });

    var total = 0.0;
    var missingCount = 0;
    var missingCost = 0.0;
    final curve = List<int>.filled(maxCostBucket + 1, 0);
    final inkCount = <String, int>{};
    final needByName = <String, (int, double)>{};
    for (final (card, qty) in rows) {
      final price = scope.prices.priceOf(card.id)?.trend ?? 0;
      total += price * qty;
      curve[costBucket(card.cost ?? 0)] += qty;
      for (final ink in card.allInks) {
        inkCount[ink] = (inkCount[ink] ?? 0) + qty;
      }
      final prev = needByName[card.fullName];
      needByName[card.fullName] = ((prev?.$1 ?? 0) + qty, price);
    }
    for (final e in needByName.entries) {
      final missing = e.value.$1 - (ownedByName[e.key] ?? 0);
      if (missing > 0) {
        missingCount += missing;
        missingCost += missing * e.value.$2;
      }
    }
    final maxCurve = curve.fold(1, (a, b) => a > b ? a : b);

    final byType = <String, List<(LorcanaCard, int)>>{};
    for (final r in rows) {
      byType.putIfAbsent(r.$1.types.isEmpty ? 'Autre' : r.$1.types.first, () => []).add(r);
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
      children: [
        // Validité
        Card(
          color: check.valid
              ? Colors.green.withValues(alpha: 0.15)
              : Colors.orange.withValues(alpha: 0.15),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Icon(check.valid ? Icons.check_circle : Icons.error_outline,
                    color: check.valid ? Colors.green : Colors.orange),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    check.valid
                        ? 'Deck valide en ${deck.format.label}'
                        : 'Pas encore valide en ${deck.format.label}',
                    style: theme.textTheme.titleSmall,
                  ),
                ),
              ]),
              for (final p in check.problems)
                Padding(padding: const EdgeInsets.only(top: 4, left: 32), child: Text('• $p')),
            ]),
          ),
        ),
        const SizedBox(height: 8),
        // Chiffres clés
        Wrap(spacing: 8, runSpacing: 8, children: [
          _Stat('Cartes', '${check.size}/$deckMinCards'),
          _Stat('Valeur du deck', euros(total)),
          _Stat('Il te manque', '$missingCount carte${missingCount > 1 ? 's' : ''}'),
          _Stat('Pour compléter', euros(missingCost)),
        ]),
        const SizedBox(height: 12),
        // Courbe de coût et encres
        Card(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text("Courbe de coût d'encre", style: theme.textTheme.titleSmall),
              const SizedBox(height: 8),
              SizedBox(
                height: 110,
                child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
                  for (var i = 0; i <= maxCostBucket; i++)
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 3),
                        child: Column(mainAxisAlignment: MainAxisAlignment.end, children: [
                          Text(curve[i] == 0 ? '' : '${curve[i]}', style: theme.textTheme.labelSmall),
                          Container(
                            height: 70 * curve[i] / maxCurve,
                            decoration: BoxDecoration(
                              color: theme.colorScheme.primary,
                              borderRadius: BorderRadius.circular(3),
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(i == maxCostBucket ? '$i+' : '$i', style: theme.textTheme.labelSmall),
                        ]),
                      ),
                    ),
                ]),
              ),
              if (inkCount.isNotEmpty) ...[
                const SizedBox(height: 12),
                Wrap(spacing: 12, runSpacing: 6, children: [
                  for (final e in inkCount.entries)
                    Row(mainAxisSize: MainAxisSize.min, children: [
                      CircleAvatar(radius: 6, backgroundColor: inkColors[e.key]),
                      const SizedBox(width: 4),
                      Text('${inkLabels[e.key] ?? e.key} : ${e.value}'),
                    ]),
                ]),
              ],
            ]),
          ),
        ),
        const SizedBox(height: 12),
        if (rows.isEmpty)
          const Padding(
            padding: EdgeInsets.all(24),
            child: Text('Le deck est vide. Ajoute des cartes depuis le catalogue, '
                'ou importe une liste depuis le menu.', textAlign: TextAlign.center),
          ),
        for (final entry in byType.entries) ...[
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 12, 4, 4),
            child: Text(
              '${prettyLabel(entry.key)} (${entry.value.fold(0, (a, r) => a + r.$2)})',
              style: theme.textTheme.titleSmall,
            ),
          ),
          for (final (card, qty) in entry.value)
            _DeckRow(
              deck: deck,
              card: card,
              quantity: qty,
              owned: ownedByName[card.fullName] ?? 0,
              illegal: check.illegal.contains(card),
            ),
        ],
      ],
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat(this.label, this.value);

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => SizedBox(
        width: 160,
        child: Card(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(label, style: Theme.of(context).textTheme.bodySmall),
              const SizedBox(height: 2),
              Text(value, style: Theme.of(context).textTheme.titleMedium),
            ]),
          ),
        ),
      );
}

class _DeckRow extends StatelessWidget {
  const _DeckRow({
    required this.deck,
    required this.card,
    required this.quantity,
    required this.owned,
    required this.illegal,
  });

  final Deck deck;
  final LorcanaCard card;
  final int quantity;
  final int owned;
  final bool illegal;

  @override
  Widget build(BuildContext context) {
    final scope = AppScope.of(context);
    final price = scope.prices.priceOf(card.id)?.trend;
    return ListTile(
      dense: true,
      contentPadding: const EdgeInsets.symmetric(horizontal: 4),
      leading: CircleAvatar(
        radius: 14,
        backgroundColor: inkColors[card.allInks.firstOrNull] ?? Colors.grey,
        child: Text('${card.cost ?? '-'}',
            style: const TextStyle(color: Colors.black, fontWeight: FontWeight.bold)),
      ),
      title: Text(card.fullName, maxLines: 1, overflow: TextOverflow.ellipsis),
      subtitle: Text([
        euros(price),
        owned >= quantity ? 'possédée' : 'possédée $owned/$quantity',
        if (illegal) 'non autorisée dans ce format',
      ].join(' · ')),
      onTap: () => Navigator.of(context).push(MaterialPageRoute(
        builder: (_) => CardDetailScreen(card: card),
      )),
      trailing: Row(mainAxisSize: MainAxisSize.min, children: [
        IconButton(
          tooltip: 'Retirer un exemplaire',
          icon: const Icon(Icons.remove_circle_outline),
          onPressed: () => scope.decks.setQuantity(deck, card.id, quantity - 1),
        ),
        Text('$quantity', style: Theme.of(context).textTheme.titleMedium),
        IconButton(
          tooltip: 'Ajouter un exemplaire',
          icon: const Icon(Icons.add_circle_outline),
          onPressed: () => scope.decks.setQuantity(deck, card.id, quantity + 1),
        ),
      ]),
    );
  }
}
