import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Comptes utilisateurs (Supabase Auth, e-mail + mot de passe).
///
/// Projet Supabase par défaut ci-dessous ; on peut le remplacer au build :
///   --dart-define=SUPABASE_URL=https://xxxx.supabase.co
///   --dart-define=SUPABASE_KEY=CLE_PUBLISHABLE
class AccountService extends ChangeNotifier {
  // La clé publishable est faite pour être embarquée dans l'app : la sécurité
  // repose sur les règles RLS de la base (supabase/migrations).
  static const _url = String.fromEnvironment(
    'SUPABASE_URL',
    defaultValue: 'https://djwlzctjoxfclzjcenrm.supabase.co',
  );
  static const _key = String.fromEnvironment(
    'SUPABASE_KEY',
    defaultValue: 'sb_publishable_5jyVQNpykj2uEYKPREfKTQ_5OsqYjVH',
  );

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

  Future<String?> signIn(String email, String password) => _guard(
    () => client!.auth.signInWithPassword(
      email: email.trim(),
      password: password,
    ),
  );

  /// Renvoie un message à afficher (erreur, ou e-mail de confirmation envoyé).
  Future<String?> signUp(String email, String password) async {
    final error = await _guard(
      () => client!.auth.signUp(email: email.trim(), password: password),
    );
    if (error != null) return error;
    return signedIn
        ? null
        : 'Compte créé. Confirme ton adresse avec le lien reçu par e-mail.';
  }

  /// Adresse de retour après la connexion chez Google ou Discord : la page
  /// du site sur le web, un lien profond vers l'app sur mobile. Ces deux
  /// adresses doivent figurer dans Supabase > Authentication > URL
  /// Configuration > Redirect URLs.
  static const mobileRedirect =
      'com.juju921.lorcanacollection://login-callback/';

  static String get _redirect =>
      kIsWeb ? '${Uri.base.origin}${Uri.base.path}' : mobileRedirect;

  /// Connexion par Google ou Discord disponible ici (web, Android, iPhone).
  static bool get socialAvailable =>
      configured &&
      (kIsWeb ||
          defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);

  /// Ouvre la page de connexion du fournisseur. Le compte est créé tout seul
  /// à la première connexion ; la session arrive ensuite par
  /// [onAuthStateChange].
  Future<String?> signInWith(OAuthProvider provider) => _guard(
    () => client!.auth.signInWithOAuth(
      provider,
      redirectTo: _redirect,
      authScreenLaunchMode: kIsWeb
          ? LaunchMode.platformDefault
          : LaunchMode.externalApplication,
    ),
  );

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
