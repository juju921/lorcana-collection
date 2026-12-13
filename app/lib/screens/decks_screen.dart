import 'package:material_ui/material_ui.dart';

import '../app_scope.dart';
import '../models/deck.dart';
import '../models/lorcana_card.dart';
import '../widgets/filter_panel.dart';
import 'coach_screen.dart';
import 'deck_builder_screen.dart';
import 'offline_coach_screen.dart';

class DecksScreen extends StatefulWidget {
  const DecksScreen({super.key});

  @override
  State<DecksScreen> createState() => _DecksScreenState();
}

class _DecksScreenState extends State<DecksScreen> {
  Future<List<LorcanaCard>>? _cards;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _cards ??= AppScope.of(context).api.allCards();
  }

  Future<void> _create() async {
    final result = await showDeckDialog(context, askInks: true);
    if (result == null || !mounted) return;
    final deck = AppScope.of(context).decks.create(result.name, result.format);
    Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => DeckBuilderScreen(deckId: deck.id, initialInks: result.inks),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final store = AppScope.of(context).decks;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Mes decks'),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: FilledButton.icon(
              onPressed: () => Navigator.of(context)
                  .push(MaterialPageRoute(builder: (_) => const OfflineCoachScreen())),
              icon: const Icon(Icons.school_outlined),
              label: const Text('Coach'),
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: FilledButton.tonalIcon(
              onPressed: () => Navigator.of(context)
                  .push(MaterialPageRoute(builder: (_) => const CoachScreen())),
              icon: const Icon(Icons.psychology_alt),
              label: const Text('Coach IA'),
            ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _create,
        icon: const Icon(Icons.add),
        label: const Text('Nouveau deck'),
      ),
      body: FutureBuilder<List<LorcanaCard>>(
        future: _cards,
        builder: (context, snap) {
          final all = snap.data ?? const [];
          final byId = {for (final c in all) c.id: c};
          final rules = FormatRules(all);
          return ListenableBuilder(
            listenable: store,
            builder: (context, _) {
              final decks = store.decks;
              if (decks.isEmpty) {
                return Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(mainAxisSize: MainAxisSize.min, children: [
                      const Icon(Icons.layers_outlined, size: 48),
                      const SizedBox(height: 12),
                      const Text(
                        "Tu n'as pas encore de deck.\n"
                        'Crée-en un, ou importe une liste existante.',
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 16),
                      FilledButton.icon(
                        onPressed: _create,
                        icon: const Icon(Icons.add),
                        label: const Text('Créer mon premier deck'),
                      ),
                    ]),
                  ),
                );
              }
              return ListView.separated(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
                itemCount: decks.length,
                separatorBuilder: (_, _) => const SizedBox(height: 8),
                itemBuilder: (context, i) {
                  final d = decks[i];
                  final check = all.isEmpty ? null : DeckCheck.of(d, byId, rules);
                  return Card(
                    child: ListTile(
                      title: Text(d.name),
                      subtitle: Text('${d.format.label} · ${d.size}/$deckMinCards cartes'),
                      leading: Row(mainAxisSize: MainAxisSize.min, children: [
                        for (final ink in check?.inks ?? const <String>{})
                          Padding(
                            padding: const EdgeInsets.only(right: 3),
                            child: CircleAvatar(radius: 7, backgroundColor: inkColors[ink]),
                          ),
                        if ((check?.inks ?? const {}).isEmpty)
                          const Icon(Icons.layers_outlined),
                      ]),
                      trailing: check == null
                          ? null
                          : Tooltip(
                              message: check.valid
                                  ? 'Deck valide'
                                  : check.problems.join('\n'),
                              child: Icon(
                                check.valid ? Icons.check_circle : Icons.error_outline,
                                color: check.valid ? Colors.green : Colors.orange,
                              ),
                            ),
                      onTap: () => Navigator.of(context).push(MaterialPageRoute(
                        builder: (_) => DeckBuilderScreen(deckId: d.id),
                      )),
                    ),
                  );
                },
              );
            },
          );
        },
      ),
    );
  }
}

typedef DeckDialogResult = ({String name, DeckFormat format, Set<String>? inks});

/// Dialogue nom + format (+ encres à la création).
Future<DeckDialogResult?> showDeckDialog(BuildContext context,
    {String name = '', DeckFormat format = DeckFormat.core, bool askInks = false}) {
  final controller = TextEditingController(text: name);
  var selected = format;
  final inks = <String>{};
  return showDialog<DeckDialogResult>(
    context: context,
    builder: (context) => StatefulBuilder(
      builder: (context, setState) {
        void submit() {
          final n = controller.text.trim();
          Navigator.pop(context, (
            name: n.isEmpty ? 'Nouveau deck' : n,
            format: selected,
            inks: askInks ? inks : null,
          ));
        }

        return AlertDialog(
          title: Text(name.isEmpty ? 'Nouveau deck' : 'Modifier le deck'),
          content: SizedBox(
            width: 440,
            child: SingleChildScrollView(
              child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
                TextField(
                  controller: controller,
                  autofocus: true,
                  decoration: const InputDecoration(labelText: 'Nom du deck'),
                  onSubmitted: (_) => submit(),
                ),
                const SizedBox(height: 16),
                Text('Format', style: Theme.of(context).textTheme.titleSmall),
                RadioGroup<DeckFormat>(
                  groupValue: selected,
                  onChanged: (v) => setState(() => selected = v!),
                  child: Column(children: [
                    for (final f in DeckFormat.values)
                      RadioListTile<DeckFormat>(
                        value: f,
                        contentPadding: EdgeInsets.zero,
                        title: Text(f.label),
                        subtitle: Text(f.description),
                      ),
                  ]),
                ),
                if (askInks) ...[
                  const SizedBox(height: 8),
                  Text('Encres (2 maximum, facultatif)',
                      style: Theme.of(context).textTheme.titleSmall),
                  const SizedBox(height: 4),
                  Text('Le catalogue sera filtré sur ces encres. Tu pourras changer ensuite.',
                      style: Theme.of(context).textTheme.bodySmall),
                  const SizedBox(height: 8),
                  Wrap(spacing: 6, runSpacing: 6, children: [
                    for (final ink in inkColors.keys)
                      FilterChip(
                        avatar: CircleAvatar(backgroundColor: inkColors[ink], radius: 7),
                        label: Text(inkLabels[ink]!),
                        selected: inks.contains(ink),
                        onSelected: !inks.contains(ink) && inks.length >= deckMaxInks
                            ? null
                            : (v) => setState(() => v ? inks.add(ink) : inks.remove(ink)),
                      ),
                  ]),
                ],
              ]),
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context), child: const Text('Annuler')),
            FilledButton(onPressed: submit, child: Text(name.isEmpty ? 'Créer et ajouter des cartes' : 'Enregistrer')),
          ],
        );
      },
    ),
  );
}
