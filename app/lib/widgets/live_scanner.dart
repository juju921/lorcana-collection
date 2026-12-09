import 'dart:async';

import 'package:camera/camera.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';
import 'package:material_ui/material_ui.dart';

import '../models/lorcana_card.dart';
import '../models/scan_matcher.dart';
import '../services/card_ocr.dart';
import '../theme.dart';

/// Caméra en direct : on vise la carte, l'app lit le texte en continu et
/// appelle [onFound] dès qu'elle a reconnu une carte. La lecture se met en
/// pause tant que [paused] est vrai (pendant que l'utilisateur choisit).
class LiveScanner extends StatefulWidget {
  const LiveScanner({
    super.key,
    required this.matcher,
    required this.paused,
    required this.onFound,
    required this.onSuggest,
    required this.onUnavailable,
    required this.onCaptureFailed,
  });

  final ScanMatcher matcher;
  final bool paused;
  final ValueChanged<ScanMatch> onFound;

  /// Cartes possibles après une seule lecture incertaine : proposées sans
  /// arrêter la caméra.
  final ValueChanged<ScanMatch> onSuggest;

  /// La caméra intégrée n'a pas pu prendre de photo (message d'erreur).
  final ValueChanged<String> onCaptureFailed;

  /// Pas de caméra ou permission refusée.
  final ValueChanged<String> onUnavailable;

  @override
  State<LiveScanner> createState() => _LiveScannerState();
}

class _LiveScannerState extends State<LiveScanner> with WidgetsBindingObserver {
  final _ocr = CardOcr();
  CameraController? _camera;
  CameraDescription? _description;
  bool _processing = false;
  bool _torch = false;
  DateTime _last = DateTime(0);

  // Pour une reconnaissance par le nom, on attend que la même carte soit lue
  // deux fois de suite, pour éviter de proposer une carte au hasard.
  String? _pendingId;
  String _hint = 'Vise la carte, bien à plat et éclairée';

  /// Début du texte lu à l'instant, affiché pour qu'on voie que ça lit.
  String _seen = '';

  // Secours : si le flux vidéo ne donne aucun texte pendant plusieurs images
  // (certains téléphones), on passe à des photos automatiques.
  int _blankFrames = 0;
  bool _photoMode = false;
  Timer? _photoTimer;
  bool _capturing = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _start();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _stop();
    _ocr.close();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.inactive) {
      _stop();
    } else if (state == AppLifecycleState.resumed && _camera == null) {
      _start();
    }
  }

  Future<void> _start() async {
    try {
      final cameras = await availableCameras();
      if (cameras.isEmpty) {
        widget.onUnavailable('Aucune caméra trouvée sur cet appareil.');
        return;
      }
      final back = cameras.firstWhere(
        (c) => c.lensDirection == CameraLensDirection.back,
        orElse: () => cameras.first,
      );
      final controller = CameraController(
        back,
        ResolutionPreset.veryHigh,
        enableAudio: false,
        imageFormatGroup: defaultTargetPlatform == TargetPlatform.android
            ? ImageFormatGroup.nv21
            : ImageFormatGroup.bgra8888,
      );
      await controller.initialize();
      if (!mounted) {
        await controller.dispose();
        return;
      }
      await controller.lockCaptureOrientation(DeviceOrientation.portraitUp);
      setState(() {
        _camera = controller;
        _description = back;
      });
      await controller.startImageStream(_onFrame);
    } on CameraException catch (e) {
      widget.onUnavailable(
        e.code == 'CameraAccessDenied' ||
                e.code == 'CameraAccessDeniedWithoutPrompt'
            ? "L'accès à la caméra est refusé. Autorise-le dans les réglages du téléphone."
            : 'Impossible d’ouvrir la caméra (${e.description ?? e.code}).',
      );
    }
  }

  Future<void> _stop() async {
    _photoTimer?.cancel();
    _photoTimer = null;
    final c = _camera;
    _camera = null;
    if (c == null) return;
    try {
      if (c.value.isStreamingImages) await c.stopImageStream();
    } catch (_) {}
    await c.dispose();
  }

  Future<void> _onFrame(CameraImage image) async {
    if (_processing || _photoMode || widget.paused || !mounted) return;
    final now = DateTime.now();
    if (now.difference(_last) < const Duration(milliseconds: 450)) return;
    _last = now;
    final input = _toInputImage(image);
    if (input == null) {
      _countBlank();
      return;
    }
    _processing = true;
    try {
      final text = await _ocr.readImage(input);
      if (!mounted || widget.paused) return;
      if (text.trim().length < 3) {
        _countBlank();
      } else {
        _blankFrames = 0;
      }
      _handle(text);
    } catch (e) {
      _setHint('Lecture du texte impossible : ${_short(e)}');
      _countBlank();
    } finally {
      _processing = false;
    }
  }

  void _countBlank() {
    _blankFrames++;
    if (_blankFrames >= 8 && !_photoMode) _startPhotoMode();
  }

  Future<void> _startPhotoMode() async {
    _photoMode = true;
    final c = _camera;
    try {
      if (c != null && c.value.isStreamingImages) await c.stopImageStream();
    } catch (_) {}
    _photoTimer = Timer.periodic(
      const Duration(milliseconds: 1400),
      (_) => _capture(auto: true),
    );
  }

  /// Photo en pleine résolution (plus nette pour le petit texte du bas).
  Future<void> _capture({bool auto = false}) async {
    final c = _camera;
    if (c == null || _capturing || (auto && widget.paused) || !mounted) return;
    setState(() => _capturing = true);
    if (!auto) _setHint('Analyse de la photo…');
    XFile file;
    try {
      file = await c.takePicture();
    } catch (e) {
      // La caméra intégrée refuse la photo sur certains téléphones : l'écran
      // parent passe alors par l'appareil photo du système.
      _photoTimer?.cancel();
      _setHint('Photo impossible : ${_short(e)}');
      if (mounted) setState(() => _capturing = false);
      widget.onCaptureFailed(_short(e));
      return;
    }
    try {
      final text = await _ocr.read(file.path);
      if (!mounted || (auto && widget.paused)) return;
      _handle(text, force: !auto);
    } catch (e) {
      _setHint('Lecture du texte impossible : ${_short(e)}');
    } finally {
      if (mounted) setState(() => _capturing = false);
    }
  }

  static String _short(Object e) {
    final t = e is CameraException
        ? '${e.code} ${e.description ?? ''}'.trim()
        : e.toString();
    return t.length > 90 ? '${t.substring(0, 90)}…' : t;
  }

  /// [force] : photo demandée par l'utilisateur, on propose tout de suite ce
  /// qu'on a trouvé.
  void _handle(String text, {bool force = false}) {
    final clean = text.replaceAll(RegExp(r'\s+'), ' ').trim();
    if (mounted) {
      setState(
        () => _seen = clean.length > 48 ? '${clean.substring(0, 48)}…' : clean,
      );
    }
    if (clean.length < 3) {
      _setHint(
        force
            ? 'Aucun texte lu : rapproche la carte et évite les reflets'
            : 'Vise la carte, bien à plat et éclairée',
      );
      return;
    }
    final match = widget.matcher.match(text);
    if (match.candidates.isEmpty) {
      _pendingId = null;
      _setHint(
        force
            ? 'Carte non reconnue : cadre bien le bas de la carte'
            : 'Rapproche-toi : le bas de la carte doit être lisible',
      );
      return;
    }
    final top = match.candidates.first.id;
    if (match.exact || force || _pendingId == top) {
      _pendingId = null;
      HapticFeedback.mediumImpact();
      widget.onFound(match);
    } else {
      _pendingId = top;
      _setHint('Carte repérée, ne bouge pas…');
      widget.onSuggest(match);
    }
  }

  void _setHint(String hint) {
    if (hint != _hint && mounted) setState(() => _hint = hint);
  }

  InputImage? _toInputImage(CameraImage image) {
    final description = _description;
    if (description == null || image.planes.isEmpty) return null;
    final rotation =
        InputImageRotationValue.fromRawValue(description.sensorOrientation) ??
        InputImageRotation.rotation0deg;
    final format = InputImageFormatValue.fromRawValue(image.format.raw);
    if (format == null) return null;
    // NV21 (Android) et BGRA (iPhone) n'ont qu'un seul plan.
    final plane = image.planes.first;
    return InputImage.fromBytes(
      bytes: plane.bytes,
      metadata: InputImageMetadata(
        size: Size(image.width.toDouble(), image.height.toDouble()),
        rotation: rotation,
        format: format,
        bytesPerRow: plane.bytesPerRow,
      ),
    );
  }

  Future<void> _toggleTorch() async {
    final c = _camera;
    if (c == null) return;
    try {
      await c.setFlashMode(_torch ? FlashMode.off : FlashMode.torch);
      setState(() => _torch = !_torch);
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final c = _camera;
    if (c == null || !c.value.isInitialized) {
      return const ColoredBox(
        color: Colors.black,
        child: Center(child: CircularProgressIndicator()),
      );
    }
    return Stack(
      fit: StackFit.expand,
      children: [
        ColoredBox(
          color: Colors.black,
          child: FittedBox(
            fit: BoxFit.cover,
            child: SizedBox(
              // L'aperçu est en paysage côté capteur : on l'inverse en portrait.
              width: c.value.previewSize?.height ?? 1080,
              height: c.value.previewSize?.width ?? 1920,
              child: CameraPreview(c),
            ),
          ),
        ),
        const _CardFrame(),
        Positioned(
          left: 16,
          right: 16,
          bottom: 96,
          child: Center(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              decoration: BoxDecoration(
                color: Colors.black.withValues(alpha: 0.65),
                borderRadius: BorderRadius.circular(24),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (!widget.paused) ...[
                    const SizedBox(
                      width: 14,
                      height: 14,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                    const SizedBox(width: 10),
                  ],
                  Flexible(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          widget.paused ? 'Lecture en pause' : _hint,
                          textAlign: TextAlign.center,
                          style: const TextStyle(color: Colors.white),
                        ),
                        if (_seen.isNotEmpty && !widget.paused)
                          Text(
                            'Texte lu : $_seen',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              color: Colors.white54,
                              fontSize: 11,
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        if (!widget.paused)
          Positioned(
            left: 0,
            right: 0,
            bottom: 16,
            child: Center(
              child: FloatingActionButton.extended(
                heroTag: 'scan-photo',
                backgroundColor: AppTheme.gold,
                foregroundColor: AppTheme.night,
                onPressed: _capturing ? null : () => _capture(),
                icon: const Icon(Icons.camera),
                label: const Text('Analyser'),
              ),
            ),
          ),
        Positioned(
          top: 12,
          right: 12,
          child: IconButton.filledTonal(
            tooltip: _torch ? 'Éteindre la lampe' : 'Allumer la lampe',
            onPressed: _toggleTorch,
            icon: Icon(_torch ? Icons.flash_on : Icons.flash_off),
          ),
        ),
      ],
    );
  }
}

/// Cadre au format d'une carte, pour guider la visée : l'extérieur du
/// cadre est assombri.
class _CardFrame extends StatelessWidget {
  const _CardFrame();

  @override
  Widget build(BuildContext context) =>
      const IgnorePointer(child: CustomPaint(painter: _FramePainter()));
}

class _FramePainter extends CustomPainter {
  const _FramePainter();

  @override
  void paint(Canvas canvas, Size size) {
    final w = (size.width * 0.72).clamp(0.0, size.height * 0.62 * 734 / 1024);
    final h = w * 1024 / 734;
    final rect = RRect.fromRectAndRadius(
      Rect.fromCenter(center: size.center(Offset.zero), width: w, height: h),
      const Radius.circular(16),
    );
    final outside = Path()
      ..fillType = PathFillType.evenOdd
      ..addRect(Offset.zero & size)
      ..addRRect(rect);
    canvas.drawPath(outside, Paint()..color = const Color(0x99000000));
    canvas.drawRRect(
      rect,
      Paint()
        ..color = AppTheme.gold
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3,
    );
  }

  @override
  bool shouldRepaint(_FramePainter oldDelegate) => false;
}

/// Choix de la carte après une détection : versions possibles en vignettes.
class CandidatePicker extends StatelessWidget {
  const CandidatePicker({
    super.key,
    required this.candidates,
    required this.selected,
    required this.onSelect,
    required this.imageBuilder,
  });

  final List<LorcanaCard> candidates;
  final LorcanaCard? selected;
  final ValueChanged<LorcanaCard> onSelect;
  final Widget Function(LorcanaCard card) imageBuilder;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 150,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: candidates.length,
        separatorBuilder: (_, _) => const SizedBox(width: 10),
        itemBuilder: (context, i) {
          final c = candidates[i];
          final isSel = selected?.id == c.id;
          return Semantics(
            selected: isSel,
            button: true,
            label: '${c.fullName}, ${c.setName}',
            child: GestureDetector(
              onTap: () => onSelect(c),
              child: SizedBox(
                width: 84,
                child: Column(
                  children: [
                    AnimatedContainer(
                      duration: const Duration(milliseconds: 150),
                      padding: const EdgeInsets.all(2),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(
                          color: isSel ? AppTheme.gold : Colors.transparent,
                          width: 2,
                        ),
                      ),
                      child: imageBuilder(c),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Set ${c.setCode} · ${c.collectorNumber}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.labelSmall,
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
