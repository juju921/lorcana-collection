import 'package:material_ui/material_ui.dart';

import '../app_scope.dart';
import '../models/coach.dart';
import '../models/lorcana_card.dart';
import '../screens/deck_screen.dart';
import '../screens/home_shell.dart';
import '../theme.dart';
import 'filter_panel.dart';

/// Pourcentage à la française, sans coupure de ligne avant « % ».
String pct(num? v) => v == null ? '–' : '${v.toStringAsFixed(1).replaceAll('.', ',')}\u00a0%';

/// Espaces insécables : « 31 top 8 » ou « 9 victoires » ne se coupent pas.
String keepTogether(String s) => s.replaceAll(' ', '\u00a0');

class InkDots extends StatelessWidget {
  const InkDots(this.inks, {super.key});
  final List<String> inks;

  @override
  Widget build(BuildContext context) => Row(mainAxisSize: MainAxisSize.min, children: [
        for (final ink in inks)
          Padding(
            padding: const EdgeInsets.only(right: 3),
            child: CircleAvatar(radius: 7, backgroundColor: inkColors[ink] ?? Colors.grey),
          ),
        if (inks.isEmpty) const Icon(Icons.layers_outlined, size: 18),
      ]);
}

class CoachAnswerCard extends StatelessWidget {
  const CoachAnswerCard({super.key, required this.answer, required this.deckId, required this.cards});

  final CoachAnswer answer;
  final String? deckId;
  final Future<List<LorcanaCard>>? cards;

  Future<void> _apply(BuildContext context) async {
    final scope = AppScope.of(context);
    final deck = deckId == null ? null : scope.decks.byId(deckId!);
    if (deck == null) return;
    final all = await cards ?? const <LorcanaCard>[];
    var unknown = <String>[];
    scope.decks.update(deck, (d) => unknown = applyDeckChanges(d.cards, answer.deckChanges, all));
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(unknown.isEmpty
          ? 'Changements appliqués à « ${deck.name} ».'
          : 'Appliqué, sauf : ${unknown.join(', ')}'),
      action: SnackBarAction(
        label: 'Voir le deck',
        onPressed: () => Navigator.of(context)
            .push(MaterialPageRoute(builder: (_) => DeckScreen(deckId: deck.id))),
      ),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final a = answer;
    final verdictColor = switch (a.verdict) {
      'favorable' => Colors.lightGreen,
      'defavorable' => Colors.redAccent,
      _ => Colors.amber,
    };
    Widget chips(List<String> items, Color color) => Wrap(spacing: 6, runSpacing: 6, children: [
          for (final i in items)
            Chip(
              label: Text(i),
              visualDensity: VisualDensity.compact,
              side: BorderSide(color: color.withValues(alpha: 0.6)),
            ),
        ]);

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            const Icon(Icons.auto_awesome, color: AppTheme.gold, size: 20),
            const SizedBox(width: 8),
            Expanded(child: Text(a.title, style: theme.textTheme.titleMedium)),
          ]),
          if (a.verdictLabel != null) ...[
            const SizedBox(height: 8),
            Chip(
              label: Text(a.verdictLabel!),
              backgroundColor: verdictColor.withValues(alpha: 0.18),
              side: BorderSide.none,
            ),
          ],
          const SizedBox(height: 8),
          Text(a.summary),
          if (a.hasMulligan) ...[
            const SizedBox(height: 16),
            Text('Mulligan', style: theme.textTheme.titleSmall),
            if (a.keep.isNotEmpty) ...[
              const SizedBox(height: 6),
              Text('À garder', style: theme.textTheme.labelMedium),
              const SizedBox(height: 4),
              chips(a.keep, Colors.lightGreen),
            ],
            if (a.toss.isNotEmpty) ...[
              const SizedBox(height: 6),
              Text('À renvoyer', style: theme.textTheme.labelMedium),
              const SizedBox(height: 4),
              chips(a.toss, Colors.redAccent),
            ],
            if (a.mulliganNotes.isNotEmpty) ...[
              const SizedBox(height: 6),
              Text(a.mulliganNotes),
            ],
          ],
          for (final s in a.sections) ...[
            const SizedBox(height: 16),
            Text(s.title, style: theme.textTheme.titleSmall),
            const SizedBox(height: 4),
            for (final item in s.items)
              Padding(
                padding: const EdgeInsets.only(top: 3),
                child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  const Text('•  '),
                  Expanded(child: Text(item)),
                ]),
              ),
          ],
          if (a.deckChanges.isNotEmpty) ...[
            const SizedBox(height: 16),
            Text('Changements conseillés', style: theme.textTheme.titleSmall),
            for (final c in a.deckChanges)
              ListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                leading: Icon(c.add ? Icons.add_circle_outline : Icons.remove_circle_outline,
                    color: c.add ? Colors.lightGreen : Colors.redAccent),
                title: Text('${c.qty} × ${c.card}'),
                subtitle: c.reason.isEmpty ? null : Text(c.reason),
              ),
            if (deckId != null)
              Align(
                alignment: Alignment.centerLeft,
                child: OutlinedButton.icon(
                  onPressed: () => _apply(context),
                  icon: const Icon(Icons.playlist_add_check),
                  label: const Text('Appliquer à mon deck'),
                ),
              ),
          ],
          if (a.basis.isNotEmpty) ...[
            const SizedBox(height: 16),
            Text(a.basis, style: theme.textTheme.bodySmall),
          ],
        ]),
      ),
    );
  }
}

/// Pastille de coût, à la couleur de l'encre de la carte.
class CostBadge extends StatelessWidget {
  const CostBadge(this.card, {super.key});
  final LorcanaCard card;

  @override
  Widget build(BuildContext context) => CircleAvatar(
        radius: 13,
        backgroundColor: (inkColors[card.allInks.firstOrNull] ?? Colors.grey).withValues(alpha: 0.85),
        child: Text('${card.cost ?? '?'}',
            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: Colors.white)),
      );
}

/// Message affiché quand le joueur doit se connecter pour utiliser le coach.
const coachSignInMessage = 'Connecte-toi pour utiliser le coach : chaque compte a son quota de questions par jour.';

/// Erreur du coach, avec un bouton « Se connecter » quand il le faut.
class CoachError extends StatelessWidget {
  const CoachError(this.text, {super.key, this.onRetry});
  final String text;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final signIn = text == coachSignInMessage || text.contains('Connecte-toi');
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(text, style: TextStyle(color: Theme.of(context).colorScheme.error)),
        const SizedBox(height: 8),
        if (signIn)
          FilledButton.icon(
            onPressed: () => openAccount(context),
            icon: const Icon(Icons.login),
            label: const Text('Se connecter'),
          ),
        if (onRetry != null) ...[
          if (signIn) const SizedBox(height: 6),
          OutlinedButton(onPressed: onRetry, child: const Text('Réessayer')),
        ],
      ]),
    );
  }
}

/// Sous le bouton du coach, pour un invité : essais gratuits et connexion.
class GuestHint extends StatelessWidget {
  const GuestHint({super.key});

  @override
  Widget build(BuildContext context) {
    final scope = AppScope.of(context);
    if (scope.account.signedIn) return const SizedBox.shrink();
    final remaining = scope.coach.guest ? scope.coach.remaining : null;
    return Padding(
      padding: const EdgeInsets.only(top: 4),
      child: Wrap(
        alignment: WrapAlignment.center,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Text(
            remaining == null
                ? 'Sans compte : 5\u00a0essais gratuits par jour.'
                : '$remaining\u00a0essai${remaining > 1 ? 's' : ''} gratuit${remaining > 1 ? 's' : ''} restant${remaining > 1 ? 's' : ''} aujourd\'hui.',
            style: Theme.of(context).textTheme.bodySmall,
          ),
          TextButton(onPressed: () => openAccount(context), child: const Text('Se connecter')),
        ],
      ),
    );
  }
}
