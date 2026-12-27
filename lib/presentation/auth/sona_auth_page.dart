import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../core/theme/thix_design_policy.dart';

enum AuthMode { signIn, signUp }

const _baseHref = String.fromEnvironment('BASE_HREF', defaultValue: '/');
const _pagesUrl = 'https://depot-data-thix-central.github.io/SONA-S.I/';
const _mobileCallback = 'com.sona.ai://login-callback';

String get _redirectUrl {
  if (!kIsWeb) return _mobileCallback;
  if (Uri.base.host == 'depot-data-thix-central.github.io') return _pagesUrl;
  return '${Uri.base.origin}$_baseHref';
}

class SonaAuthPage extends StatefulWidget {
  const SonaAuthPage({super.key, required this.mode});
  final AuthMode mode;

  @override
  State<SonaAuthPage> createState() => _SonaAuthPageState();
}

class _SonaAuthPageState extends State<SonaAuthPage> {
  final _email = TextEditingController();
  final _pass = TextEditingController();
  late AuthMode _mode = widget.mode;
  StreamSubscription<AuthState>? _authSub;
  bool _loading = false;
  bool _obscure = true;
  String? _error;
  String? _info;

  SupabaseClient get _sb => Supabase.instance.client;
  String get _from =>
      GoRouterState.of(context).uri.queryParameters['from'] ?? '/thix-ia';

  @override
  void initState() {
    super.initState();
    // Quitte la page dès que la session arrive (retour de Google).
    _authSub = _sb.auth.onAuthStateChange.listen(
      (data) {
        if (data.event == AuthChangeEvent.signedIn && mounted) context.go(_from);
      },
      onError: (Object e) {
        if (mounted) {
          setState(() => _error = 'La connexion a échoué. Réessayez.');
        }
      },
    );
  }

  @override
  void dispose() {
    _authSub?.cancel();
    _email.dispose();
    _pass.dispose();
    super.dispose();
  }

  Future<void> _run(Future<void> Function() fn) async {
    setState(() {
      _loading = true;
      _error = null;
      _info = null;
    });
    try {
      await fn();
    } on AuthException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } catch (_) {
      if (mounted) setState(() => _error = 'Erreur réseau. Réessayez.');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _submit() async {
    final email = _email.text.trim();
    final pass = _pass.text;
    if (email.isEmpty || pass.length < 8) {
      setState(() => _error = 'Email valide + mot de passe ≥ 8 caractères.');
      return;
    }
    await _run(() async {
      if (_mode == AuthMode.signIn) {
        await _sb.auth.signInWithPassword(email: email, password: pass);
      } else {
        final res = await _sb.auth.signUp(
          email: email,
          password: pass,
          emailRedirectTo: _redirectUrl,
        );
        if (res.session == null && mounted) {
          setState(
            () => _info = 'Compte créé. Vérifiez votre email pour confirmer.',
          );
        }
      }
    });
  }

  Future<void> _google() async {
    await _run(() async {
      await _sb.auth.signInWithOAuth(
        OAuthProvider.google,
        redirectTo: _redirectUrl,
        authScreenLaunchMode: LaunchMode.externalApplication,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: ThixPolicy.surface,
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'SONA S.I',
                    style: ThixPolicy.h2Style,
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 6),
                  Text(
                    _mode == AuthMode.signIn
                        ? 'Connectez-vous'
                        : 'Créez votre compte',
                    textAlign: TextAlign.center,
                    style: ThixPolicy.bodySmallStyle,
                  ),
                  const SizedBox(height: 24),
                  TextField(
                    controller: _email,
                    keyboardType: TextInputType.emailAddress,
                    decoration: const InputDecoration(
                      labelText: 'Email',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _pass,
                    obscureText: _obscure,
                    decoration: InputDecoration(
                      labelText: 'Mot de passe',
                      border: const OutlineInputBorder(),
                      suffixIcon: IconButton(
                        icon: Icon(
                          _obscure ? Icons.visibility_off : Icons.visibility,
                        ),
                        onPressed: () => setState(() => _obscure = !_obscure),
                      ),
                    ),
                  ),
                  if (_error != null) ...[
                    const SizedBox(height: 12),
                    Text(_error!, style: TextStyle(color: ThixPolicy.danger)),
                  ],
                  if (_info != null) ...[
                    const SizedBox(height: 12),
                    Text(_info!, style: TextStyle(color: ThixPolicy.success)),
                  ],
                  const SizedBox(height: 20),
                  SizedBox(
                    height: 50,
                    child: FilledButton(
                      onPressed: _loading ? null : _submit,
                      child: _loading
                          ? const SizedBox(
                              width: 22,
                              height: 22,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : Text(
                              _mode == AuthMode.signIn
                                  ? 'Se connecter'
                                  : 'Créer le compte',
                            ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  OutlinedButton.icon(
                    onPressed: _loading ? null : _google,
                    icon: const Icon(Icons.g_mobiledata, size: 28),
                    label: const Text('Continuer avec Google'),
                  ),
                  TextButton(
                    onPressed: () => setState(
                      () => _mode = _mode == AuthMode.signIn
                          ? AuthMode.signUp
                          : AuthMode.signIn,
                    ),
                    child: Text(
                      _mode == AuthMode.signIn
                          ? 'Pas de compte ? S’inscrire'
                          : 'Déjà un compte ? Se connecter',
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
