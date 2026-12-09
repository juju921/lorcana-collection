import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show OAuthProvider;

import '../app_scope.dart';
import '../services/account_service.dart';

class AccountScreen extends StatefulWidget {
  const AccountScreen({super.key});

  @override
  State<AccountScreen> createState() => _AccountScreenState();
}

class _AccountScreenState extends State<AccountScreen> {
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _busy = false;
  String? _message;

  Future<void> _run(Future<String?> Function() action) async {
    setState(() {
      _busy = true;
      _message = null;
    });
    final message = await action();
    if (!mounted) return;
    setState(() {
      _busy = false;
      _message = message;
    });
  }

  @override
  Widget build(BuildContext context) {
    final scope = AppScope.of(context);
    final account = scope.account;
    return Scaffold(
      appBar: AppBar(title: const Text('Compte')),
      body: ListenableBuilder(
        listenable: Listenable.merge([account, scope.collection]),
        builder: (context, _) {
          if (!AccountService.configured) {
            return const Center(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: Text(
                  "Les comptes ne sont pas encore activés dans cette version.\n"
                  "Ta collection est enregistrée sur cet appareil.",
                  textAlign: TextAlign.center,
                ),
              ),
            );
          }
          return Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: ListView(
                padding: const EdgeInsets.all(24),
                children: account.signedIn
                    ? _signedIn(context, account)
                    : _signedOut(account),
              ),
            ),
          );
        },
      ),
    );
  }

  List<Widget> _signedIn(BuildContext context, AccountService account) {
    final store = AppScope.of(context).collection;
    return [
      const Icon(Icons.cloud_done_outlined, size: 48),
      const SizedBox(height: 12),
      Text('Connecté : ${account.user!.email ?? account.user!.userMetadata?['full_name'] ?? 'compte'}', textAlign: TextAlign.center),
      const SizedBox(height: 8),
      Text(
        store.syncing ? 'Synchronisation…' : store.syncError ?? 'Ta collection et ta wishlist sont synchronisées sur tous tes appareils.',
        textAlign: TextAlign.center,
      ),
      const SizedBox(height: 24),
      OutlinedButton(
        onPressed: account.signOut,
        child: const Text('Se déconnecter'),
      ),
    ];
  }

  List<Widget> _signedOut(AccountService account) => [
    const Text(
      'Connecte-toi pour retrouver ta collection sur ton téléphone, '
      'ton ordinateur et le web.',
      textAlign: TextAlign.center,
    ),
    if (AccountService.socialAvailable) ...[
      const SizedBox(height: 24),
      _SocialButton(
        label: 'Continuer avec Google',
        letter: 'G',
        background: Colors.white,
        foreground: const Color(0xFF1F1F1F),
        onPressed: _busy
            ? null
            : () => _run(() => account.signInWith(OAuthProvider.google)),
      ),
      const SizedBox(height: 12),
      _SocialButton(
        label: 'Continuer avec Discord',
        icon: Icons.discord,
        background: const Color(0xFF5865F2),
        foreground: Colors.white,
        onPressed: _busy
            ? null
            : () => _run(() => account.signInWith(OAuthProvider.discord)),
      ),
      const SizedBox(height: 8),
      const Text(
        'Pas encore de compte ? Il est créé automatiquement à la première connexion.',
        textAlign: TextAlign.center,
        style: TextStyle(color: Colors.white60, fontSize: 12),
      ),
      const SizedBox(height: 20),
      const Row(
        children: [
          Expanded(child: Divider()),
          Padding(
            padding: EdgeInsets.symmetric(horizontal: 12),
            child: Text('ou avec ton e-mail'),
          ),
          Expanded(child: Divider()),
        ],
      ),
    ],
    const SizedBox(height: 24),
    TextField(
      controller: _email,
      keyboardType: TextInputType.emailAddress,
      autofillHints: const [AutofillHints.email],
      decoration: const InputDecoration(labelText: 'E-mail'),
    ),
    const SizedBox(height: 12),
    TextField(
      controller: _password,
      obscureText: true,
      autofillHints: const [AutofillHints.password],
      decoration: const InputDecoration(
        labelText: 'Mot de passe (8 caractères minimum)',
      ),
    ),
    const SizedBox(height: 24),
    FilledButton(
      onPressed: _busy
          ? null
          : () => _run(() => account.signIn(_email.text, _password.text)),
      child: const Text('Se connecter'),
    ),
    const SizedBox(height: 8),
    TextButton(
      onPressed: _busy
          ? null
          : () => _run(() => account.signUp(_email.text, _password.text)),
      child: const Text('Créer un compte'),
    ),
    if (_message != null) ...[
      const SizedBox(height: 16),
      Text(_message!, textAlign: TextAlign.center),
    ],
  ];
}

/// Bouton de connexion aux couleurs du fournisseur.
class _SocialButton extends StatelessWidget {
  const _SocialButton({
    required this.label,
    required this.background,
    required this.foreground,
    required this.onPressed,
    this.icon,
    this.letter,
  });

  final String label;
  final IconData? icon;
  final String? letter;
  final Color background;
  final Color foreground;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return FilledButton(
      onPressed: onPressed,
      style: FilledButton.styleFrom(
        backgroundColor: background,
        foregroundColor: foreground,
        minimumSize: const Size.fromHeight(50),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          if (icon != null)
            Icon(icon, size: 22)
          else
            Text(
              letter ?? '',
              style: const TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w800,
                color: Color(0xFF4285F4),
              ),
            ),
          const SizedBox(width: 12),
          Text(label, style: const TextStyle(fontWeight: FontWeight.w600)),
        ],
      ),
    );
  }
}
