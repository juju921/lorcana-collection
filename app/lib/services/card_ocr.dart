import 'package:flutter/foundation.dart';
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';

/// Lecture du texte d'une carte (ML Kit, sur l'appareil, hors ligne).
/// Disponible sur iPhone et Android uniquement.
class CardOcr {
  static bool get available =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);

  TextRecognizer? _recognizer;
  TextRecognizer get _r =>
      _recognizer ??= TextRecognizer(script: TextRecognitionScript.latin);

  /// Texte d'une photo enregistrée.
  Future<String> read(String imagePath) async =>
      (await _r.processImage(InputImage.fromFilePath(imagePath))).text;

  /// Texte d'une image de la caméra en direct.
  Future<String> readImage(InputImage image) async =>
      (await _r.processImage(image)).text;

  Future<void> close() async {
    await _recognizer?.close();
    _recognizer = null;
  }
}
