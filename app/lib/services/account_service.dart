import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Comptes utilisateurs (Supabase Auth, e-mail + mot de passe).
///
/// Réglage au build :
///   --dart-define=SUPABASE_URL=https://xxxx.supabase.co
///   --dart-define=SUPABASE_KEY=CLE_PUBLISHABLE
/// Sans ces valeurs, l'app fonctionne hors ligne, sans compte.
class AccountService extends ChangeNotifier {
  static const _url = String.fromEnvironment('SUPABASE_URL');
  static const _key = String.fromEnvironment('SUPABASE_KEY');

  static bool get configured => _url.isNotEmpty && _key.isNotEmpty;

  StreamSubscription<AuthState>? _sub;

  static Future<void> initialize() async {
    if (!configured) return;
    await Supabase.initialize(url: _url, publishableKey: _key);
  }

  SupabaseClient? get client => configured ? Supabase.instance.client : null;
  User? get user => client?.auth.currentUser;
  bool get signedIn => user != null;

  void listen() {
    _sub = client?.auth.onAuthStateChange.listen((_) => notifyListeners());
  }

  Future<String?> signIn(String email, String password) => _guard(() =>
      client!.auth.signInWithPassword(email: email.trim(), password: password));

  /// Renvoie un message à afficher (erreur, ou e-mail de confirmation envoyé).
  Future<String?> signUp(String email, String password) async {
    final error = await _guard(
        () => client!.auth.signUp(email: email.trim(), password: password));
    if (error != null) return error;
    return signedIn
        ? null
        : 'Compte créé. Confirme ton adresse avec le lien reçu par e-mail.';
  }

  Future<void> signOut() async => client?.auth.signOut();

  Future<String?> _guard(Future<Object?> Function() action) async {
    try {
      await action();
      return null;
    } on AuthException catch (e) {
      return e.message;
    } catch (e) {
      return 'Erreur : $e';
    }
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }
}
