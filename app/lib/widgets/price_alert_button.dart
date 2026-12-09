import 'package:material_ui/material_ui.dart';

import '../app_scope.dart';
import '../format.dart';
import '../models/lorcana_card.dart';
import '../models/price_alert.dart';
import '../theme.dart';

/// Cloche « Alerte prix » : prévient quand le prix de la carte monte fort.
class PriceAlertButton extends StatelessWidget {
  const PriceAlertButton({super.key, required this.card});

  final LorcanaCard card;

  @override
  Widget build(BuildContext context) {
    final scope = AppScope.of(context);
    return ListenableBuilder(
      listenable: Listenable.merge([scope.alerts, scope.prices]),
      builder: (context, _) {
        final alert = scope.alerts.alertOf(card.id);
        final price = scope.prices.priceOf(card.id);
        if (price?.trend == null && alert == null) {
          return const Padding(
            padding: EdgeInsets.only(top: 4),
            child: Text(
              'Alerte prix indisponible : pas encore de prix pour cette carte.',
              style: TextStyle(color: Colors.white54, fontSize: 12),
            ),
          );
        }
        return OutlinedButton.icon(
          onPressed: () => showPriceAlertSheet(context, card),
          icon: Icon(
            alert == null
                ? Icons.notifications_none
                : Icons.notifications_active,
            color: alert == null ? null : AppTheme.gold,
          ),
          label: Text(
            alert == null
                ? 'Me prévenir si le prix monte'
                : 'Alerte à +${alert.percent} % (${euros(alert.targetPrice)})',
          ),
        );
      },
    );
  }
}

Future<void> showPriceAlertSheet(BuildContext context, LorcanaCard card) {
  return showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    builder: (_) => _AlertSheet(card: card),
  );
}

class _AlertSheet extends StatefulWidget {
  const _AlertSheet({required this.card});

  final LorcanaCard card;

  @override
  State<_AlertSheet> createState() => _AlertSheetState();
}

class _AlertSheetState extends State<_AlertSheet> {
  static const _choices = [10, 20, 50, 100];
  int _percent = 20;
  bool _foil = false;
  bool _ready = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_ready) return;
    _ready = true;
    final existing = AppScope.of(context).alerts.alertOf(widget.card.id);
    if (existing != null) {
      _percent = existing.percent;
      _foil = existing.foil;
    }
  }

  @override
  Widget build(BuildContext context) {
    final scope = AppScope.of(context);
    final text = Theme.of(context).textTheme;
    final price = scope.prices.priceOf(widget.card.id);
    final existing = scope.alerts.alertOf(widget.card.id);
    final hasFoil = price?.trendFoil != null;
    final current = price?.priceFor(foil: _foil && hasFoil);
    // Une alerte existante garde son prix de départ, sauf changement de version.
    final base = existing != null && existing.foil == _foil
        ? existing.basePrice
        : current;
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Alerte de hausse de prix', style: text.titleLarge),
            const SizedBox(height: 4),
            Text(
              widget.card.fullName,
              style: text.bodyMedium?.copyWith(color: Colors.white70),
            ),
            const SizedBox(height: 16),
            if (hasFoil) ...[
              SegmentedButton<bool>(
                segments: const [
                  ButtonSegment(value: false, label: Text('Normal')),
                  ButtonSegment(value: true, label: Text('Foil')),
                ],
                selected: {_foil},
                onSelectionChanged: (s) => setState(() => _foil = s.first),
              ),
              const SizedBox(height: 16),
            ],
            Text('Préviens-moi si le prix monte de :', style: text.titleSmall),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              children: [
                for (final p in _choices)
                  ChoiceChip(
                    label: Text('+$p %'),
                    selected: _percent == p,
                    onSelected: (_) => setState(() => _percent = p),
                  ),
              ],
            ),
            const SizedBox(height: 16),
            if (base != null)
              Text(
                'Prix de départ ${euros(base)} → alerte à partir de '
                '${euros(base * (1 + _percent / 100))}.',
              ),
            const SizedBox(height: 4),
            const Text(
              'Les prix sont mis à jour chaque matin. L\'alerte s\'affiche sur '
              'l\'accueil de l\'app.',
              style: TextStyle(color: Colors.white54, fontSize: 12),
            ),
            const SizedBox(height: 20),
            FilledButton.icon(
              onPressed: base == null
                  ? null
                  : () {
                      scope.alerts.set(
                        PriceAlert(
                          cardId: widget.card.id,
                          basePrice: base,
                          percent: _percent,
                          foil: _foil && hasFoil,
                        ),
                      );
                      Navigator.pop(context);
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(
                            'Alerte posée : tu seras prévenu à +$_percent %.',
                          ),
                        ),
                      );
                    },
              icon: const Icon(Icons.notifications_active),
              label: Text(
                existing == null
                    ? 'Activer l\'alerte'
                    : 'Mettre à jour l\'alerte',
              ),
            ),
            if (existing != null)
              TextButton(
                onPressed: () {
                  scope.alerts.remove(widget.card.id);
                  Navigator.pop(context);
                },
                child: const Text('Supprimer l\'alerte'),
              ),
          ],
        ),
      ),
    );
  }
}
