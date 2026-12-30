import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

enum AuthMode { signIn, signUp }

const _baseHref = String.fromEnvironment('BASE_HREF', defaultValue: '/');
const _pagesUrl = 'https://depot-data-thix-central.github.io/SONA-S.I/';
const _mobileCallback = 'com.sona.ai://login-callback';

const _termsUrl = 'https://www.thixid.com/sona-conditions-dutilisation';
const _privacyUrl = 'https://www.thixid.com/politique-de-confidentialit%C3%A9';

const _iris = Color(0xFF6C4CF1);
const _ink = Color(0xFF221B35);
const _soft = Color(0xFF766F8A);
const _line = Color(0xFFEDEAF6);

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
  final _code = TextEditingController();
  final _trap = TextEditingController(); // champ piège : doit rester vide
  final _openedAt = DateTime.now();

  static int _failures = 0;
  static DateTime? _lockedUntil;

  late AuthMode _mode = widget.mode;
  StreamSubscription<AuthState>? _authSub;
  Timer? _ticker;
  DateTime? _resendAt;
  bool _verifying = false;
  bool _loading = false;
  bool _obscure = true;
  bool _acceptTerms = false;
  bool _acceptPrivacy = false;
  String? _error;
  String? _info;

  SupabaseClient get _sb => Supabase.instance.client;
  String get _cleanEmail => _email.text.trim().toLowerCase();

  int _secondsLeft(DateTime? until) {
    if (until == null) return 0;
    final s = until.difference(DateTime.now()).inSeconds;
    return s > 0 ? s + 1 : 0;
  }

  /// Destination interne uniquement : bloque les redirections externes.
  String get _from {
    final from = GoRouterState.of(context).uri.queryParameters['from'];
    final safe = from != null && from.startsWith('/') && !from.startsWith('//') && !from.contains('\\');
    return safe ? from : '/thix-ia';
  }

  @override
  void initState() {
    super.initState();
    _authSub = _sb.auth.onAuthStateChange.listen(
      (data) {
        if (data.event == AuthChangeEvent.signedIn && mounted) {
          _failures = 0;
          _lockedUntil = null;
          context.go(_from);
        }
      },
      onError: (Object _) {
        if (mounted) setState(() => _error = 'La connexion a échoué. Réessayez.');
      },
    );
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted && (_lockedUntil != null || _resendAt != null)) {
        setState(() {
          if (_secondsLeft(_lockedUntil) == 0) _lockedUntil = null;
          if (_secondsLeft(_resendAt) == 0) _resendAt = null;
        });
      }
    });
  }

  @override
  void dispose() {
    _authSub?.cancel();
    _ticker?.cancel();
    for (final c in [_email, _pass, _code, _trap]) {
      c.dispose();
    }
    super.dispose();
  }

  void _registerFailure() {
    _failures++;
    if (_failures >= 5) {
      final seconds = (30 * (1 << (_failures - 5).clamp(0, 5))).clamp(30, 900);
      _lockedUntil = DateTime.now().add(Duration(seconds: seconds));
    }
  }

  bool _looksAutomated() {
    if (_trap.text.isNotEmpty) {
      setState(() => _error = 'Demande refusée.');
      return true;
    }
    if (DateTime.now().difference(_openedAt) < const Duration(seconds: 2)) {
      setState(() => _error = 'Patientez un instant puis réessayez.');
      return true;
    }
    return false;
  }

  Future<void> _openLegal(String url) async {
    final uri = Uri.parse(url);
    try {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {
      if (mounted) setState(() => _error = 'Impossible d’ouvrir le lien.');
    }
  }

  Future<void> _run(Future<void> Function() action) async {
    if (_loading || _secondsLeft(_lockedUntil) > 0 || _looksAutomated()) return;
    setState(() {
      _loading = true;
      _error = null;
      _info = null;
    });
    try {
      await action();
    } on AuthException catch (e) {
      final message = e.message.toLowerCase();
      if (mounted) {
        setState(() {
          if (message.contains('not confirmed')) {
            _verifying = true;
            _info = 'Email non confirmé. Touchez « Renvoyer le code ».';
          } else {
            _registerFailure();
            _error = e.statusCode == '429'
                ? 'Trop de tentatives. Patientez quelques minutes.'
                : _verifying
                    ? 'Code incorrect ou expiré.'
                    : _mode == AuthMode.signIn
                        ? 'Email ou mot de passe incorrect.'
                        : 'Inscription impossible. Vérifiez vos informations.';
          }
        });
      }
    } catch (_) {
      if (mounted) setState(() => _error = 'Erreur réseau. Réessayez.');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _submit() async {
    final email = _cleanEmail;
    final pass = _pass.text;
    if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(email) || pass.isEmpty) {
      setState(() => _error = 'Saisissez un email valide et votre mot de passe.');
      return;
    }
    if (_mode == AuthMode.signUp) {
      if (!_acceptTerms || !_acceptPrivacy) {
        setState(() => _error = 'Vous devez accepter les conditions d’utilisation et la politique de confidentialité.');
        return;
      }
      if (pass.length < 10 || !RegExp(r'[A-Za-z]').hasMatch(pass) || !RegExp(r'\d').hasMatch(pass)) {
        setState(() => _error = 'Mot de passe : 10 caractères minimum, avec lettres et chiffres.');
        return;
      }
    }
    await _run(() async {
      if (_mode == AuthMode.signIn) {
        await _sb.auth.signInWithPassword(email: email, password: pass);
      } else {
        final res = await _sb.auth.signUp(email: email, password: pass);
        if (res.session == null && mounted) {
          setState(() {
            _verifying = true;
            _resendAt = DateTime.now().add(const Duration(seconds: 60));
            _info = 'Si cette adresse est nouvelle, un code vient de lui être envoyé.';
          });
        }
      }
    });
  }

  Future<void> _verify() async {
    final code = _code.text.trim();
    if (code.length < 6) {
      setState(() => _error = 'Saisissez le code reçu par email.');
      return;
    }
    await _run(() async {
      await _sb.auth.verifyOTP(type: OtpType.signup, email: _cleanEmail, token: code);
    });
  }

  Future<void> _resend() => _run(() async {
        await _sb.auth.resend(type: OtpType.signup, email: _cleanEmail);
        if (mounted) {
          setState(() {
            _resendAt = DateTime.now().add(const Duration(seconds: 60));
            _info = 'Nouveau code demandé. Vérifiez aussi les spams.';
          });
        }
      });

  Future<void> _google() => _run(() async {
        await _sb.auth.signInWithOAuth(
          OAuthProvider.google,
          redirectTo: _redirectUrl,
          authScreenLaunchMode: LaunchMode.externalApplication,
        );
      });

  void _switch(VoidCallback change) => setState(() {
        change();
        _error = null;
        _info = null;
      });

  InputDecoration _decoration(String label, IconData icon, {Widget? suffix}) => InputDecoration(
        labelText: label,
        counterText: '',
        prefixIcon: Icon(icon, size: 19, color: _soft),
        suffixIcon: suffix,
        filled: true,
        fillColor: Colors.white,
        enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: _line)),
        focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: _iris, width: 1.5)),
      );

  Widget _message(String text, Color color) => Padding(
        padding: const EdgeInsets.only(top: 12),
        child: Text(text, textAlign: TextAlign.center, style: TextStyle(color: color, fontSize: 12.5)),
      );

  Widget _legalRow({
    required bool value,
    required ValueChanged<bool?> onChanged,
    required String prefix,
    required String linkLabel,
    required String url,
  }) =>
      Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 30,
            height: 30,
            child: Checkbox(
              value: value,
              onChanged: onChanged,
              activeColor: _iris,
              materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
              visualDensity: VisualDensity.compact,
            ),
          ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Wrap(
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(prefix, style: const TextStyle(fontSize: 12.2, color: _ink)),
                  GestureDetector(
                    onTap: () => _openLegal(url),
                    child: Text(
                      linkLabel,
                      style: const TextStyle(
                        fontSize: 12.2,
                        color: _iris,
                        fontWeight: FontWeight.w700,
                        decoration: TextDecoration.underline,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      );

  @override
  Widget build(BuildContext context) {
    final locked = _secondsLeft(_lockedUntil);
    final resend = _secondsLeft(_resendAt);
    final blocked = _loading || locked > 0;
    final signIn = _mode == AuthMode.signIn;

    return Scaffold(
      backgroundColor: const Color(0xFFFBFAFF),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 400),
              child: AutofillGroup(
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  const Icon(Icons.verified_user_outlined, size: 34, color: _iris),
                  const SizedBox(height: 10),
                  const Text('NYIKA IA', textAlign: TextAlign.center, style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: _ink)),
                  const SizedBox(height: 4),
                  Text(
                    _verifying ? 'Confirmez votre email' : (signIn ? 'Connectez-vous' : 'Créez votre compte'),
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontSize: 13, color: _soft),
                  ),
                  const SizedBox(height: 22),
                  // Champ piège : invisible et ignoré par le clavier et les lecteurs d'écran.
                  Offstage(
                    child: ExcludeSemantics(
                      child: ExcludeFocus(
                        child: TextField(controller: _trap, autofillHints: null),
                      ),
                    ),
                  ),
                  if (_verifying) ...[
                    Text(_cleanEmail, textAlign: TextAlign.center, style: const TextStyle(fontWeight: FontWeight.w700, color: _ink)),
                    const SizedBox(height: 12),
                    TextField(
                      controller: _code,
                      keyboardType: TextInputType.number,
                      maxLength: 10,
                      autofillHints: const [AutofillHints.oneTimeCode],
                      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                      textAlign: TextAlign.center,
                      style: const TextStyle(fontSize: 22, letterSpacing: 6, fontWeight: FontWeight.w700),
                      decoration: _decoration('Code reçu par email', Icons.pin_outlined),
                      onSubmitted: (_) => _verify(),
                    ),
                  ] else ...[
                    TextField(
                      controller: _email,
                      keyboardType: TextInputType.emailAddress,
                      maxLength: 254,
                      autocorrect: false,
                      autofillHints: const [AutofillHints.email],
                      decoration: _decoration('Email', Icons.mail_outline_rounded),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: _pass,
                      obscureText: _obscure,
                      maxLength: 72,
                      enableSuggestions: false,
                      autocorrect: false,
                      autofillHints: [signIn ? AutofillHints.password : AutofillHints.newPassword],
                      decoration: _decoration(
                        'Mot de passe',
                        Icons.lock_outline_rounded,
                        suffix: IconButton(
                          icon: Icon(_obscure ? Icons.visibility_off_outlined : Icons.visibility_outlined, size: 19),
                          onPressed: () => setState(() => _obscure = !_obscure),
                        ),
                      ),
                      onSubmitted: (_) => _submit(),
                    ),
                    if (!signIn) ...[
                      const SizedBox(height: 14),
                      _legalRow(
                        value: _acceptTerms,
                        onChanged: (v) => setState(() => _acceptTerms = v ?? false),
                        prefix: 'J’accepte les ',
                        linkLabel: 'Conditions d’utilisation',
                        url: _termsUrl,
                      ),
                      const SizedBox(height: 6),
                      _legalRow(
                        value: _acceptPrivacy,
                        onChanged: (v) => setState(() => _acceptPrivacy = v ?? false),
                        prefix: 'J’ai lu et j’accepte la ',
                        linkLabel: 'Politique de confidentialité',
                        url: _privacyUrl,
                      ),
                    ],
                  ],
                  if (locked > 0)
                    _message('Trop d’essais. Réessayez dans $locked s.', const Color(0xFFD64545))
                  else if (_error != null)
                    _message(_error!, const Color(0xFFD64545)),
                  if (_info != null) _message(_info!, const Color(0xFF0B8A71)),
                  const SizedBox(height: 18),
                  FilledButton(
                    onPressed: blocked
                        ? null
                        : (!signIn && !_verifying && (!_acceptTerms || !_acceptPrivacy))
                            ? () {
                                setState(() => _error = 'Vous devez accepter les conditions d’utilisation et la politique de confidentialité.');
                              }
                            : (_verifying ? _verify : _submit),
                    style: FilledButton.styleFrom(
                      backgroundColor: _iris,
                      foregroundColor: Colors.white,
                      disabledBackgroundColor: _iris.withValues(alpha: 0.45),
                      disabledForegroundColor: Colors.white,
                      minimumSize: const Size.fromHeight(48),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                    ),
                    child: _loading
                        ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: _iris))
                        : Text(_verifying ? 'Vérifier le code' : (signIn ? 'Se connecter' : 'Créer le compte')),
                  ),
                  if (_verifying) ...[
                    TextButton(
                      onPressed: blocked || resend > 0 ? null : _resend,
                      child: Text(resend > 0 ? 'Renvoyer le code ($resend s)' : 'Renvoyer le code'),
                    ),
                    TextButton(
                      onPressed: _loading
                          ? null
                          : () => _switch(() {
                                _verifying = false;
                                _code.clear();
                              }),
                      child: const Text('Modifier l’email'),
                    ),
                  ] else ...[
                    const SizedBox(height: 10),
                    OutlinedButton.icon(
                      onPressed: blocked ? null : _google,
                      icon: const Icon(Icons.g_mobiledata, size: 28),
                      label: const Text('Continuer avec Google'),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: _ink,
                        side: const BorderSide(color: _line),
                        minimumSize: const Size.fromHeight(48),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                      ),
                    ),
                    TextButton(
                      onPressed: _loading ? null : () => _switch(() => _mode = signIn ? AuthMode.signUp : AuthMode.signIn),
                      child: Text(signIn ? 'Pas de compte ? S’inscrire' : 'Déjà un compte ? Se connecter'),
                    ),
                  ],
                ]),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
