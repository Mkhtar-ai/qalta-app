import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../state.dart';
import '../theme.dart';
import '../widgets/common.dart';

/// Клавиатура PIN-кода: 4 точки и цифры. Работает и с клавиатурой компьютера.
class PinPad extends StatefulWidget {
  final String title;
  final String? subtitle;
  final String? error;
  final Future<void> Function(String pin) onDone;
  final VoidCallback? onBio;
  final Widget? footer;
  const PinPad({super.key, required this.title, this.subtitle, this.error, required this.onDone, this.onBio, this.footer});

  @override
  State<PinPad> createState() => PinPadState();
}

class PinPadState extends State<PinPad> with SingleTickerProviderStateMixin {
  String pin = '';
  bool busy = false;
  late final AnimationController shake = AnimationController(vsync: this, duration: const Duration(milliseconds: 380));
  final focus = FocusNode();

  void clear({bool error = false}) {
    setState(() => pin = '');
    if (error) {
      shake.forward(from: 0);
      HapticFeedback.heavyImpact();
    }
  }

  Future<void> _press(String d) async {
    if (busy || pin.length >= 4) return;
    HapticFeedback.selectionClick();
    setState(() => pin += d);
    if (pin.length == 4) {
      busy = true;
      await Future.delayed(const Duration(milliseconds: 120));
      try {
        await widget.onDone(pin);
      } finally {
        busy = false;
      }
    }
  }

  void _back() {
    if (pin.isEmpty || busy) return;
    setState(() => pin = pin.substring(0, pin.length - 1));
  }

  @override
  void dispose() {
    shake.dispose();
    focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final primary = context.cs.primary;
    return Focus(
      focusNode: focus,
      autofocus: true,
      onKeyEvent: (_, e) {
        if (e is! KeyDownEvent) return KeyEventResult.ignored;
        final ch = e.character;
        if (ch != null && RegExp(r'^[0-9]$').hasMatch(ch)) {
          _press(ch);
          return KeyEventResult.handled;
        }
        if (e.logicalKey == LogicalKeyboardKey.backspace) {
          _back();
          return KeyEventResult.handled;
        }
        return KeyEventResult.ignored;
      },
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Text(widget.title, textAlign: TextAlign.center, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 20)),
        if (widget.subtitle != null) ...[
          const SizedBox(height: 8),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Text(widget.subtitle!, textAlign: TextAlign.center, style: TextStyle(color: context.q.muted, height: 1.4)),
          ),
        ],
        const SizedBox(height: 26),
        AnimatedBuilder(
          animation: shake,
          builder: (_, child) {
            final v = shake.value;
            final dx = v == 0 || v == 1 ? 0.0 : 12 * (1 - v) * (((v * 8).floor().isEven) ? 1 : -1);
            return Transform.translate(offset: Offset(dx, 0), child: child);
          },
          child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            for (var i = 0; i < 4; i++)
              AnimatedContainer(
                duration: const Duration(milliseconds: 140),
                margin: const EdgeInsets.symmetric(horizontal: 11),
                width: 16,
                height: 16,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: i < pin.length ? primary : Colors.transparent,
                  border: Border.all(color: i < pin.length ? primary : context.q.muted, width: 2),
                ),
              ),
          ]),
        ),
        SizedBox(
          height: 44,
          child: Center(
            child: widget.error == null
                ? null
                : Text(widget.error!, textAlign: TextAlign.center, style: const TextStyle(color: kRed, fontSize: 13.5)),
          ),
        ),
        for (final row in const [
          ['1', '2', '3'],
          ['4', '5', '6'],
          ['7', '8', '9'],
        ])
          Row(mainAxisAlignment: MainAxisAlignment.center, children: [for (final d in row) _Key(label: d, onTap: () => _press(d))]),
        Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          widget.onBio == null
              ? const SizedBox(width: 92, height: 80)
              : _Key(icon: bioIcon, onTap: widget.onBio!, plain: true),
          _Key(label: '0', onTap: () => _press('0')),
          _Key(icon: Icons.backspace_outlined, onTap: _back, plain: true),
        ]),
        ?widget.footer,
      ]),
    );
  }
}

class _Key extends StatelessWidget {
  final String? label;
  final IconData? icon;
  final VoidCallback onTap;
  final bool plain;
  const _Key({this.label, this.icon, required this.onTap, this.plain = false});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        child: Material(
          color: plain ? Colors.transparent : context.q.card,
          shape: const CircleBorder(),
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: onTap,
            child: SizedBox(
              width: 72,
              height: 68,
              child: Center(
                child: label != null
                    ? Text(label!, style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w600))
                    : Icon(icon, size: 28, color: context.cs.primary),
              ),
            ),
          ),
        ),
      );
}

/// Экран блокировки: PIN-код или Face ID перед входом в приложение.
class LockScreen extends StatefulWidget {
  const LockScreen({super.key});
  @override
  State<LockScreen> createState() => _LockScreenState();
}

class _LockScreenState extends State<LockScreen> {
  final pad = GlobalKey<PinPadState>();
  String? error;

  @override
  void initState() {
    super.initState();
    final s = context.read<AppState>();
    // Сразу предлагаем Face ID, если он включён.
    if (s.security?.bioEnabled ?? false) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _bio());
    }
  }

  Future<void> _bio() async {
    await context.read<AppState>().unlockWithBio();
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final t = s.t;
    final bio = s.security?.bioEnabled ?? false;
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(vertical: 20),
            child: Column(children: [
              const AppLogo(size: 64),
              const SizedBox(height: 14),
              Text('${t('locked_hello')} ${s.profile.name}', style: TextStyle(color: context.q.muted)),
              const SizedBox(height: 18),
              PinPad(
                key: pad,
                title: t('pin_enter'),
                error: error,
                onBio: bio ? _bio : null,
                onDone: (pin) async {
                  final ok = await s.unlockWithPin(pin);
                  if (!mounted || ok) return;
                  final left = 5 - (s.security?.failures ?? 5);
                  setState(() => error = '${t('pin_wrong')} $left');
                  pad.currentState?.clear(error: true);
                },
                footer: Padding(
                  padding: const EdgeInsets.only(top: 10),
                  child: TextButton(
                    onPressed: () async {
                      final ok = await showDialog<bool>(
                        context: context,
                        builder: (ctx) => AlertDialog(
                          title: Text(t('pin_forgot')),
                          content: Text(t('pin_forgot_text')),
                          actions: [
                            TextButton(onPressed: () => Navigator.pop(ctx), child: Text(t('cancel'))),
                            TextButton(onPressed: () => Navigator.pop(ctx, true), child: Text(t('logout'))),
                          ],
                        ),
                      );
                      if (ok == true) s.forgotPin();
                    },
                    child: Text(t('pin_forgot')),
                  ),
                ),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}

/// Создание PIN-кода: ввести и повторить. Используется после регистрации и в настройках.
class PinSetupScreen extends StatefulWidget {
  /// true — открыт из настроек (есть кнопка «назад», нет «Позже»).
  final bool fromSettings;
  const PinSetupScreen({super.key, this.fromSettings = false});
  @override
  State<PinSetupScreen> createState() => _PinSetupScreenState();
}

class _PinSetupScreenState extends State<PinSetupScreen> {
  final pad = GlobalKey<PinPadState>();
  String? first;
  String? error;

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final t = s.t;
    return Scaffold(
      appBar: widget.fromSettings ? AppBar() : null,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(vertical: 20),
            child: Column(children: [
              Icon(Icons.lock_outline, size: 44, color: context.cs.primary),
              const SizedBox(height: 16),
              PinPad(
                key: pad,
                title: first == null ? t('pin_create') : t('pin_repeat'),
                subtitle: first == null ? t('pin_create_sub') : null,
                error: error,
                onDone: (pin) async {
                  if (first == null) {
                    setState(() {
                      first = pin;
                      error = null;
                    });
                    pad.currentState?.clear();
                    return;
                  }
                  if (pin != first) {
                    setState(() {
                      first = null;
                      error = t('pin_mismatch');
                    });
                    pad.currentState?.clear(error: true);
                    return;
                  }
                  final nav = Navigator.of(context);
                  final messenger = ScaffoldMessenger.of(context);
                  await s.setPin(pin);
                  if (widget.fromSettings) nav.pop();
                  messenger.showSnackBar(SnackBar(content: Text(t('pin_saved'))));
                  // Предлагаем Face ID, если устройство умеет.
                  if (s.bioAvailable && !(s.security?.bioEnabled ?? false)) {
                    if (nav.mounted) await offerBio(nav.context, s);
                  }
                },
                footer: widget.fromSettings
                    ? null
                    : Padding(
                        padding: const EdgeInsets.only(top: 10),
                        child: TextButton(onPressed: s.skipPinSetup, child: Text(t('pin_later'))),
                      ),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}

/// Спросить, включить ли Face ID, и включить.
Future<void> offerBio(BuildContext context, AppState s) async {
  final t = s.t;
  final messenger = ScaffoldMessenger.maybeOf(context);
  final yes = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      icon: Icon(bioIcon, size: 36),
      title: Text(t('enable_bio_q')),
      content: Text(t('bio_sub')),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx), child: Text(t('pin_later'))),
        TextButton(onPressed: () => Navigator.pop(ctx, true), child: Text(t('enable'))),
      ],
    ),
  );
  if (yes != true) return;
  final ok = await s.enableBio();
  messenger?.showSnackBar(SnackBar(content: Text(ok ? t('bio_on') : t('bio_unavailable'))));
}

/// Проверить текущий PIN (для смены/отключения в настройках).
Future<bool> confirmPin(BuildContext context) async {
  final r = await Navigator.of(context).push<bool>(MaterialPageRoute(builder: (_) => const _ConfirmPin()));
  return r == true;
}

class _ConfirmPin extends StatefulWidget {
  const _ConfirmPin();
  @override
  State<_ConfirmPin> createState() => _ConfirmPinState();
}

class _ConfirmPinState extends State<_ConfirmPin> {
  final pad = GlobalKey<PinPadState>();
  String? error;
  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final t = s.t;
    final bio = s.security?.bioEnabled ?? false;
    return Scaffold(
      appBar: AppBar(),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            child: PinPad(
              key: pad,
              title: t('pin_current'),
              error: error,
              onBio: bio
                  ? () async {
                      final nav = Navigator.of(context);
                      if (await s.security!.verifyBio()) nav.pop(true);
                    }
                  : null,
              onDone: (pin) async {
                final nav = Navigator.of(context);
                if (await s.security!.checkPin(pin)) {
                  nav.pop(true);
                } else {
                  setState(() => error = t('pin_wrong').split('.').first);
                  pad.currentState?.clear(error: true);
                }
              },
            ),
          ),
        ),
      ),
    );
  }
}

/// Значок биометрии: отпечаток на Android, лицо на iPhone и в браузере.
IconData get bioIcon =>
    !kIsWeb && defaultTargetPlatform == TargetPlatform.android ? Icons.fingerprint : Icons.face_retouching_natural;
