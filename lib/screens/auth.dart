import 'package:flutter/foundation.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../l10n.dart';
import '../services/local_auth.dart';
import '../state.dart';
import '../theme.dart';
import '../widgets/common.dart';

class AuthScreen extends StatefulWidget {
  const AuthScreen({super.key});
  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  int tab = 0;
  final name = TextEditingController();
  final email = TextEditingController();
  final pass = TextEditingController();
  bool busy = false;
  bool hide = true;
  String? error;

  String _err(Object e, String lang) {
    if (e is AuthError) {
      if (e.code == 'demo-reset') return tr(lang, 'demo_reset');
      if (e.code == 'missing-name') return tr(lang, 'missing_name');
    }
    final code = e is FirebaseAuthException ? e.code : (e is AuthError ? e.code : null);
    if (code != null) {
      final m = {
        'invalid-email': {'ru': 'Неверный адрес почты', 'kk': 'Пошта мекенжайы қате', 'en': 'Invalid email'},
        'invalid-credential': {
          'ru': 'Неверная почта или пароль',
          'kk': 'Пошта немесе құпия сөз қате',
          'en': 'Wrong email or password',
        },
        'wrong-password': {'ru': 'Неверный пароль', 'kk': 'Құпия сөз қате', 'en': 'Wrong password'},
        'user-not-found': {'ru': 'Такой пользователь не найден', 'kk': 'Пайдаланушы табылмады', 'en': 'User not found'},
        'email-already-in-use': {
          'ru': 'Эта почта уже зарегистрирована',
          'kk': 'Бұл пошта тіркелген',
          'en': 'Email already registered',
        },
        'weak-password': {
          'ru': 'Пароль слишком простой (минимум 6 символов)',
          'kk': 'Құпия сөз тым қарапайым (кемінде 6 таңба)',
          'en': 'Password too weak (min 6 chars)',
        },
        'too-many-requests': {
          'ru': 'Слишком много попыток, попробуйте позже',
          'kk': 'Әрекет тым көп, кейінірек көріңіз',
          'en': 'Too many attempts, try later',
        },
        'operation-not-allowed': {
          'ru': 'Вход по почте ещё не включён в Firebase',
          'kk': 'Firebase-те поштамен кіру әлі қосылмаған',
          'en': 'Email sign-in is not enabled in Firebase yet',
        },
        'configuration-not-found': {
          'ru': 'Вход по почте ещё не включён в Firebase',
          'kk': 'Firebase-те поштамен кіру әлі қосылмаған',
          'en': 'Email sign-in is not enabled in Firebase yet',
        },
        'network-request-failed': {'ru': 'Нет интернета', 'kk': 'Интернет жоқ', 'en': 'No internet connection'},
      }[code];
      return m?[lang] ?? (e is FirebaseAuthException ? e.message : null) ?? code;
    }
    return '$e';
  }

  Future<void> _run(Future<void> Function() f) async {
    final lang = context.read<AppState>().lang;
    setState(() {
      busy = true;
      error = null;
    });
    try {
      await f();
    } catch (e) {
      if (mounted) setState(() => error = _err(e, lang));
    }
    if (mounted) setState(() => busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final t = s.t;
    final cloud = s.cloud;
    // На Android вход через Google работает только в сборке с постоянным
    // ключом подписи (GitHub передаёт QALTA_GOOGLE_MOBILE=true, когда ключ есть).
    final showGoogle = kIsWeb || const bool.fromEnvironment('QALTA_GOOGLE_MOBILE');
    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                for (final l in langNames.entries)
                  Padding(
                    padding: const EdgeInsets.only(left: 6),
                    child: ChoiceChip(
                      label: Text(l.value),
                      selected: s.lang == l.key,
                      showCheckmark: false,
                      onSelected: (_) => s.setLang(l.key),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 18),
            const Center(child: AppLogo(size: 84)),
            const SizedBox(height: 14),
            Center(
              child: Text(
                'Qalta',
                style: Theme.of(context).textTheme.headlineLarge?.copyWith(fontWeight: FontWeight.w800),
              ),
            ),
            const SizedBox(height: 6),
            Text(
              t('tagline'),
              textAlign: TextAlign.center,
              style: TextStyle(color: context.q.muted),
            ),
            const SizedBox(height: 22),
            ...[
              Segmented(labels: [t('login'), t('register')], value: tab, onChanged: (v) => setState(() => tab = v)),
              const SizedBox(height: 18),
              if (tab == 1) ...[
                Label(t('your_name')),
                TextField(controller: name, textCapitalization: TextCapitalization.words),
                const SizedBox(height: 14),
              ],
              Label(t('email')),
              TextField(
                controller: email,
                keyboardType: TextInputType.emailAddress,
                autofillHints: const [AutofillHints.email],
              ),
              const SizedBox(height: 14),
              Label(t('password')),
              TextField(
                controller: pass,
                obscureText: hide,
                autofillHints: const [AutofillHints.password],
                onSubmitted: (_) => _submit(s),
                decoration: InputDecoration(
                  suffixIcon: IconButton(
                    icon: Icon(hide ? Icons.visibility_outlined : Icons.visibility_off_outlined),
                    onPressed: () => setState(() => hide = !hide),
                  ),
                ),
              ),
              if (tab == 0)
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton(
                    onPressed: () {
                      final messenger = ScaffoldMessenger.of(context);
                      _run(() async {
                        await s.resetPassword(email.text);
                        messenger.showSnackBar(SnackBar(content: Text(t('reset_sent'))));
                      });
                    },
                    child: Text(t('forgot')),
                  ),
                ),
              if (error != null)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(error!, style: const TextStyle(color: kRed)),
                ),
              const SizedBox(height: 12),
              FilledButton(
                onPressed: busy ? null : () => _submit(s),
                child: busy
                    ? const SizedBox(
                        width: 22,
                        height: 22,
                        child: CircularProgressIndicator(strokeWidth: 2.4, color: Colors.white),
                      )
                    : Text(tab == 0 ? t('do_login') : t('do_register')),
              ),
              if (!cloud || showGoogle) ...[
                const SizedBox(height: 14),
                Row(
                  children: [
                    const Expanded(child: Divider()),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      child: Text(t('or'), style: TextStyle(color: context.q.muted)),
                    ),
                    const Expanded(child: Divider()),
                  ],
                ),
                const SizedBox(height: 14),
                if (cloud)
                  OutlinedButton.icon(
                    onPressed: busy ? null : () => _run(s.google),
                    icon: const Text(
                      'G',
                      style: TextStyle(fontWeight: FontWeight.w800, fontSize: 18, color: Color(0xFF4285F4)),
                    ),
                    label: Text(t('google')),
                  )
                else
                  OutlinedButton(onPressed: busy ? null : () => s.demo(name.text.trim()), child: Text(t('demo_quick'))),
              ],
              const SizedBox(height: 28),
              Text(
                cloud ? t('cloud_note') : t('demo_accounts_note'),
                textAlign: TextAlign.center,
                style: TextStyle(color: context.q.muted, fontSize: 12),
              ),
            ],
          ],
        ),
      ),
    );
  }

  void _submit(AppState s) {
    if (busy) return;
    if (tab == 0) {
      _run(() => s.signIn(email.text, pass.text));
    } else {
      final messenger = ScaffoldMessenger.of(context);
      final t = s.t;
      _run(() async {
        await s.register(name.text, email.text, pass.text);
        if (s.cloud) messenger.showSnackBar(SnackBar(content: Text(t('verify_sent'))));
      });
    }
  }
}
