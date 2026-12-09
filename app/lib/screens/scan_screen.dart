import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../app_scope.dart';
import '../format.dart';
import '../models/lorcana_card.dart';
import '../models/scan_matcher.dart';
import '../services/card_ocr.dart';
import '../widgets/card_image.dart';
import '../widgets/quick_add_panel.dart';

/// Ajout de cartes par photo (mobile) ou par saisie rapide « set-numéro ».
class ScanScreen extends StatefulWidget {
  const ScanScreen({super.key});

  @override
  State<ScanScreen> createState() => _ScanScreenState();
}

class _ScanScreenState extends State<ScanScreen> {
  final _picker = ImagePicker();
  final _ocr = CardOcr();
  final _quick = TextEditingController();
  ScanMatcher? _matcher;
  ScanMatch? _result;
  LorcanaCard? _selected;
  bool _busy = false;
  String? _message;
  final List<LorcanaCard> _history = [];

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_matcher == null) {
      AppScope.of(context).api.allCards().then((cards) {
        if (mounted) setState(() => _matcher = ScanMatcher(cards));
      });
    }
  }

  @override
  void dispose() {
    _quick.dispose();
    super.dispose();
  }

  void _show(ScanMatch match, {String? emptyMessage}) {
    setState(() {
      _result = match;
      _selected = match.candidates.length == 1 ? match.candidates.first : null;
      _message = match.candidates.isEmpty ? emptyMessage : null;
      if (_selected != null) {
        HapticFeedback.mediumImpact();
        _remember(_selected!);
      }
    });
  }

  void _remember(LorcanaCard card) {
    _history.remove(card);
    _history.insert(0, card);
  }

  Future<void> _scan(ImageSource source) async {
    final matcher = _matcher;
    if (matcher == null) return;
    final photo = await _picker.pickImage(source: source, maxWidth: 2000, imageQuality: 90);
    if (photo == null) return;
    setState(() {
      _busy = true;
      _message = null;
    });
    try {
      final text = await _ocr.read(photo.path);
      _show(matcher.match(text),
          emptyMessage: "Carte non reconnue. Reprends la photo bien à plat, avec le bas de la "
              "carte lisible (ex. « 123/204 • FR • 7 »), ou utilise la saisie rapide.");
    } catch (e) {
      setState(() => _message = 'La lecture a échoué : $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _submitQuick() {
    final matcher = _matcher;
    if (matcher == null) return;
    final card = matcher.quickEntry(_quick.text);
    if (card != null) {
      _show(ScanMatch([card], exact: true));
      _quick.clear();
    } else {
      setState(() {
        _result = null;
        _selected = null;
        _message = 'Aucune carte pour « ${_quick.text} ». Écris le numéro du set puis celui '
            'de la carte, par exemple 7-123.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final canPhoto = CardOcr.available;
    return Scaffold(
      appBar: AppBar(title: const Text('Scanner des cartes')),
      body: _matcher == null
          ? const Center(child: CircularProgressIndicator())
          : Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 640),
                child: ListView(padding: const EdgeInsets.all(16), children: [
                  if (canPhoto) ...[
                    Text('Prends la carte en photo, bien à plat et éclairée. '
                        'Le petit texte en bas à gauche (ex. « 123/204 • FR • 7 ») '
                        'suffit à la reconnaître, quelle que soit sa langue.'),
                    const SizedBox(height: 12),
                    Row(children: [
                      Expanded(
                        child: FilledButton.icon(
                          onPressed: _busy ? null : () => _scan(ImageSource.camera),
                          icon: const Icon(Icons.photo_camera),
                          label: const Text('Prendre une photo'),
                        ),
                      ),
                      const SizedBox(width: 8),
                      OutlinedButton.icon(
                        onPressed: _busy ? null : () => _scan(ImageSource.gallery),
                        icon: const Icon(Icons.photo_library_outlined),
                        label: const Text('Galerie'),
                      ),
                    ]),
                  ] else
                    Card(
                      child: ListTile(
                        leading: const Icon(Icons.phone_iphone),
                        title: const Text('Le scan par photo est dans l\'app iPhone et Android.'),
                        subtitle: const Text(
                            'Ici, utilise la saisie rapide : le numéro du set puis celui de la carte.'),
                      ),
                    ),
                  const SizedBox(height: 20),
                  Text('Saisie rapide', style: theme.textTheme.titleSmall),
                  const SizedBox(height: 6),
                  Row(children: [
                    Expanded(
                      child: TextField(
                        controller: _quick,
                        textInputAction: TextInputAction.go,
                        decoration: const InputDecoration(
                          border: OutlineInputBorder(),
                          hintText: 'Set-numéro, ex. 7-123',
                          helperText: 'Le set est le dernier nombre en bas de la carte.',
                        ),
                        onSubmitted: (_) => _submitQuick(),
                      ),
                    ),
                    const SizedBox(width: 8),
                    FilledButton.tonal(onPressed: _submitQuick, child: const Text('Trouver')),
                  ]),
                  if (_busy) ...[
                    const SizedBox(height: 24),
                    const Center(child: CircularProgressIndicator()),
                    const SizedBox(height: 8),
                    const Center(child: Text('Lecture de la carte…')),
                  ],
                  if (_message != null) ...[
                    const SizedBox(height: 16),
                    Card(
                      color: Colors.orange.withValues(alpha: 0.15),
                      child: Padding(padding: const EdgeInsets.all(12), child: Text(_message!)),
                    ),
                  ],
                  if (_result != null && _result!.candidates.length > 1 && _selected == null) ...[
                    const SizedBox(height: 16),
                    Text('Quelle carte est-ce ?', style: theme.textTheme.titleSmall),
                    for (final c in _result!.candidates)
                      ListTile(
                        leading: SizedBox(width: 40, child: CardImage(url: c.imageSmall, radius: 4)),
                        title: Text(c.fullName),
                        subtitle: Text('${c.setName} · n° ${c.collectorNumber}'),
                        onTap: () => setState(() {
                          _selected = c;
                          _remember(c);
                        }),
                      ),
                  ],
                  if (_selected != null) ...[
                    const SizedBox(height: 16),
                    _Found(card: _selected!, exact: _result?.exact ?? false),
                    const SizedBox(height: 8),
                    QuickAddPanel(card: _selected!),
                    if (canPhoto)
                      Padding(
                        padding: const EdgeInsets.only(top: 8),
                        child: FilledButton.icon(
                          onPressed: _busy ? null : () => _scan(ImageSource.camera),
                          icon: const Icon(Icons.photo_camera),
                          label: const Text('Scanner la carte suivante'),
                        ),
                      ),
                  ],
                  if (_history.length > 1) ...[
                    const SizedBox(height: 24),
                    Text('Scannées pendant cette session', style: theme.textTheme.titleSmall),
                    for (final c in _history.skip(1))
                      ListTile(
                        dense: true,
                        title: Text(c.fullName),
                        subtitle: Text('${c.setName} · n° ${c.collectorNumber}'),
                        trailing: Text(
                            'x${AppScope.of(context).collection.quantityOf(c.id)}'),
                        onTap: () => setState(() => _selected = c),
                      ),
                  ],
                ]),
              ),
            ),
    );
  }
}

class _Found extends StatelessWidget {
  const _Found({required this.card, required this.exact});

  final LorcanaCard card;
  final bool exact;

  @override
  Widget build(BuildContext context) {
    final price = AppScope.of(context).prices.priceOf(card.id)?.trend;
    return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
      SizedBox(width: 90, child: CardImage(url: card.imageNormal ?? card.imageSmall)),
      const SizedBox(width: 12),
      Expanded(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Icon(exact ? Icons.check_circle : Icons.help_outline,
                size: 18, color: exact ? Colors.green : Colors.orange),
            const SizedBox(width: 6),
            Text(exact ? 'Carte reconnue' : 'Vérifie que c\'est la bonne carte'),
          ]),
          const SizedBox(height: 6),
          Text(card.fullName, style: Theme.of(context).textTheme.titleMedium),
          Text('${card.setName} · n° ${card.collectorNumber} · ${card.rarity.replaceAll('_', ' ')}'),
          const SizedBox(height: 4),
          Text('Prix tendance : ${euros(price)}'),
        ]),
      ),
    ]);
  }
}
