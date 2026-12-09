import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../theme.dart';
import '../widgets/filter_panel.dart' show inkColors, inkLabels;

/// Compteur de lore pour une partie à deux. Le premier à 20 gagne.
///
/// Sur téléphone, la moitié du haut est retournée : on pose l'appareil entre
/// les deux joueurs et chacun lit son score dans son sens.
class LoreCounterScreen extends StatefulWidget {
  const LoreCounterScreen({super.key});

  static const goal = 20;

  @override
  State<LoreCounterScreen> createState() => _LoreCounterScreenState();
}

class _Player {
  _Player(this.name, this.ink);
  String name;
  String ink;
  int lore = 0;
}

class _LoreCounterScreenState extends State<LoreCounterScreen> {
  final _players = [
    _Player('Joueur 1', 'Amethyst'),
    _Player('Joueur 2', 'Amber'),
  ];
  final List<(int, int)> _history = []; // (joueur, variation) pour annuler
  bool _faceToFace = true;

  void _change(int player, int delta) {
    final p = _players[player];
    final next = (p.lore + delta).clamp(0, 99);
    if (next == p.lore) return;
    HapticFeedback.selectionClick();
    setState(() {
      _history.add((player, next - p.lore));
      p.lore = next;
    });
    if (p.lore >= LoreCounterScreen.goal &&
        p.lore - delta < LoreCounterScreen.goal) {
      HapticFeedback.heavyImpact();
    }
  }

  void _undo() {
    if (_history.isEmpty) return;
    setState(() {
      final (player, delta) = _history.removeLast();
      _players[player].lore -= delta;
    });
  }

  Future<void> _reset() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Nouvelle partie ?'),
        content: const Text('Les deux compteurs repartent à 0.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Annuler'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Remettre à 0'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    setState(() {
      for (final p in _players) {
        p.lore = 0;
      }
      _history.clear();
    });
  }

  Future<void> _edit(int index) async {
    final p = _players[index];
    final name = TextEditingController(text: p.name);
    var ink = p.ink;
    final saved = await showDialog<bool>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialog) => AlertDialog(
          title: const Text('Joueur'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              TextField(
                controller: name,
                autofocus: true,
                decoration: const InputDecoration(labelText: 'Nom'),
              ),
              const SizedBox(height: 16),
              const Text('Couleur'),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final i in inkColors.keys)
                    ChoiceChip(
                      avatar: CircleAvatar(
                        backgroundColor: inkColors[i],
                        radius: 7,
                      ),
                      label: Text(inkLabels[i]!),
                      selected: ink == i,
                      onSelected: (_) => setDialog(() => ink = i),
                    ),
                ],
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Annuler'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Enregistrer'),
            ),
          ],
        ),
      ),
    );
    if (saved == true) {
      setState(() {
        p.name = name.text.trim().isEmpty ? p.name : name.text.trim();
        p.ink = ink;
      });
    }
    name.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final portrait = size.height > size.width;
    final rotateTop = portrait && _faceToFace;
    final panels = [
      for (var i = 0; i < 2; i++)
        Expanded(
          child: RotatedBox(
            quarterTurns: i == 0 && rotateTop ? 2 : 0,
            child: _PlayerPanel(
              player: _players[i],
              onChange: (d) => _change(i, d),
              onEdit: () => _edit(i),
            ),
          ),
        ),
    ];
    final controls = _Controls(
      vertical: !portrait,
      canUndo: _history.isNotEmpty,
      faceToFace: _faceToFace,
      showFaceToFace: portrait,
      onUndo: _undo,
      onReset: _reset,
      onToggleFaceToFace: () => setState(() => _faceToFace = !_faceToFace),
      onClose: () => Navigator.of(context).maybePop(),
    );
    return Scaffold(
      body: SafeArea(
        child: portrait
            ? Column(children: [panels[0], controls, panels[1]])
            : Row(children: [panels[0], controls, panels[1]]),
      ),
    );
  }
}

class _PlayerPanel extends StatelessWidget {
  const _PlayerPanel({
    required this.player,
    required this.onChange,
    required this.onEdit,
  });

  final _Player player;
  final ValueChanged<int> onChange;
  final VoidCallback onEdit;

  @override
  Widget build(BuildContext context) {
    final color = inkColors[player.ink]!;
    final won = player.lore >= LoreCounterScreen.goal;
    final text = Theme.of(context).textTheme;
    return Container(
      margin: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            color.withValues(alpha: 0.45),
            color.withValues(alpha: 0.15),
          ],
        ),
        border: Border.all(
          color: won ? AppTheme.gold : color.withValues(alpha: 0.6),
          width: won ? 3 : 1,
        ),
      ),
      child: LayoutBuilder(
        builder: (context, box) {
          final big = (box.maxHeight * 0.38).clamp(48.0, 160.0);
          return Stack(
            children: [
              // Toucher la moitié gauche retire 1, la moitié droite ajoute 1.
              Row(
                children: [
                  Expanded(
                    child: _TapZone(
                      label: 'Retirer 1 lore',
                      onTap: () => onChange(-1),
                    ),
                  ),
                  Expanded(
                    child: _TapZone(
                      label: 'Ajouter 1 lore',
                      onTap: () => onChange(1),
                    ),
                  ),
                ],
              ),
              IgnorePointer(
                child: Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        '${player.lore}',
                        style: TextStyle(
                          fontSize: big,
                          fontWeight: FontWeight.w800,
                          height: 1,
                          color: Colors.white,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        won
                            ? 'Victoire !'
                            : '${LoreCounterScreen.goal - player.lore} lore avant la victoire',
                        style: text.bodyMedium?.copyWith(
                          color: won ? AppTheme.gold : Colors.white70,
                          fontWeight: won ? FontWeight.w700 : null,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              Positioned(
                top: 8,
                left: 8,
                right: 8,
                child: Center(
                  child: TextButton.icon(
                    onPressed: onEdit,
                    icon: CircleAvatar(backgroundColor: color, radius: 7),
                    label: Text(
                      player.name,
                      style: text.titleMedium?.copyWith(
                        color: Colors.white,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
              ),
              Positioned(
                left: 12,
                right: 12,
                bottom: 12,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    _RoundButton(
                      icon: Icons.remove,
                      label: 'Retirer 1',
                      onTap: () => onChange(-1),
                    ),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        for (final n in [2, 3])
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 4),
                            child: ActionChip(
                              label: Text('+$n'),
                              onPressed: () => onChange(n),
                            ),
                          ),
                      ],
                    ),
                    _RoundButton(
                      icon: Icons.add,
                      label: 'Ajouter 1',
                      onTap: () => onChange(1),
                    ),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _TapZone extends StatelessWidget {
  const _TapZone({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: label,
    child: InkWell(
      borderRadius: BorderRadius.circular(24),
      onTap: onTap,
      child: const SizedBox.expand(),
    ),
  );
}

class _RoundButton extends StatelessWidget {
  const _RoundButton({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => IconButton.filledTonal(
    tooltip: label,
    iconSize: 32,
    style: IconButton.styleFrom(minimumSize: const Size(56, 56)),
    onPressed: onTap,
    icon: Icon(icon),
  );
}

class _Controls extends StatelessWidget {
  const _Controls({
    required this.vertical,
    required this.canUndo,
    required this.faceToFace,
    required this.showFaceToFace,
    required this.onUndo,
    required this.onReset,
    required this.onToggleFaceToFace,
    required this.onClose,
  });

  final bool vertical;
  final bool canUndo;
  final bool faceToFace;
  final bool showFaceToFace;
  final VoidCallback onUndo;
  final VoidCallback onReset;
  final VoidCallback onToggleFaceToFace;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final buttons = [
      IconButton(
        tooltip: 'Fermer',
        onPressed: onClose,
        icon: const Icon(Icons.close),
      ),
      IconButton(
        tooltip: 'Annuler le dernier changement',
        onPressed: canUndo ? onUndo : null,
        icon: const Icon(Icons.undo),
      ),
      IconButton(
        tooltip: 'Nouvelle partie',
        onPressed: onReset,
        icon: const Icon(Icons.restart_alt),
      ),
      if (showFaceToFace)
        IconButton(
          tooltip: faceToFace
              ? 'Afficher les deux scores dans le même sens'
              : 'Retourner le score du haut (face à face)',
          isSelected: faceToFace,
          onPressed: onToggleFaceToFace,
          icon: const Icon(Icons.screen_rotation_alt),
        ),
    ];
    return vertical
        ? Column(mainAxisAlignment: MainAxisAlignment.center, children: buttons)
        : Row(mainAxisAlignment: MainAxisAlignment.center, children: buttons);
  }
}
