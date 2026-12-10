import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

/// Client de l'API développeur de Lorcanahunter
/// (https://lorcanahunter.com/developers). Accès sur demande : OAuth2
/// « client credentials », 60 requêtes / minute et 10 000 / jour.
class LorcanaHunter {
  LorcanaHunter(this.clientId, this.clientSecret, {http.Client? client})
      : _http = client ?? http.Client();

  static const base = 'https://lorcanahunter.com';
  static const userAgent = 'lorcana-collection-coach/0.1';
  static const scopes = 'tournaments:read decks:read';

  final String clientId;
  final String clientSecret;
  final http.Client _http;
  String? _token;
  DateTime _lastCall = DateTime.fromMillisecondsSinceEpoch(0);

  Future<void> authenticate() async {
    final res = await _http.post(
      Uri.parse('$base/api/oauth/token'),
      headers: {'User-Agent': userAgent},
      body: {
        'grant_type': 'client_credentials',
        'client_id': clientId,
        'client_secret': clientSecret,
        'scope': scopes,
      },
    );
    if (res.statusCode != 200) {
      throw HttpException('Jeton Lorcanahunter refusé (HTTP ${res.statusCode}) : ${res.body}');
    }
    _token = (jsonDecode(res.body) as Map)['access_token'] as String?;
    if (_token == null) throw const HttpException('Réponse sans access_token');
  }

  /// GET sur /api/v1, en restant sous 60 requêtes par minute.
  Future<Object?> get(String path, [Map<String, String>? query]) async {
    for (var attempt = 0;; attempt++) {
      final wait = const Duration(milliseconds: 1100) - DateTime.now().difference(_lastCall);
      if (!wait.isNegative) await Future.delayed(wait);
      _lastCall = DateTime.now();
      final res = await _http.get(
        Uri.parse('$base/api/v1$path').replace(queryParameters: query),
        headers: {'Authorization': 'Bearer $_token', 'User-Agent': userAgent, 'Accept': 'application/json'},
      );
      if (res.statusCode == 429 && attempt < 3) {
        final retry = int.tryParse(res.headers['retry-after'] ?? '') ?? 30;
        stdout.writeln('  limite atteinte, pause de ${retry}s');
        await Future.delayed(Duration(seconds: retry));
        continue;
      }
      if (res.statusCode == 404) return null;
      if (res.statusCode != 200) {
        throw HttpException('HTTP ${res.statusCode} sur $path : ${res.body}');
      }
      return jsonDecode(utf8.decode(res.bodyBytes));
    }
  }
}
