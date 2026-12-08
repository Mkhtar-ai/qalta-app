import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../firebase_options.dart';
import '../l10n.dart';
import '../state.dart';
import '../theme.dart';
import '../widgets/common.dart';
import 'lock.dart';
import '../platform/kaspi.dart';
import '../widgets/kaspi_setup.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final t = s.t;
    final p = s.profile;
    Future<void> editNum(String title, double v, void Function(double) save) async {
      final r = await askAmount(context, title, initial: v);
      if (r != null) save(r);
    }

    return Scaffold(
      appBar: AppBar(title: Text(t('settings'), style: const TextStyle(fontWeight: FontWeight.w800))),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
        children: [
          QCard(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
            child: Column(children: [
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(t('your_name')),
                trailing: Text(p.name, style: const TextStyle(fontWeight: FontWeight.w700)),
                subtitle: s.email.isEmpty ? null : Text(s.email),
                onTap: () async {
                  final c = TextEditingController(text: p.name);
                  final r = await showDialog<String>(
                    context: context,
                    builder: (ctx) => AlertDialog(
                      title: Text(t('your_name')),
                      content: TextField(controller: c, autofocus: true),
                      actions: [
                        TextButton(onPressed: () => Navigator.pop(ctx), child: Text(t('cancel'))),
                        TextButton(onPressed: () => Navigator.pop(ctx, c.text.trim()), child: Text(t('save'))),
                      ],
                    ),
                  );
                  if (r != null && r.isNotEmpty) s.saveProfile(p.copyWith(name: r));
                },
              ),
              const Divider(height: 1),
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(t('start_balance')),
                trailing: Text(money(p.startBalance), style: const TextStyle(fontWeight: FontWeight.w700)),
                onTap: () => editNum(t('start_balance'), p.startBalance, (v) => s.saveProfile(p.copyWith(startBalance: v))),
              ),
              const Divider(height: 1),
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(t('daily_limit')),
                trailing: Text(money(p.dailyLimit), style: const TextStyle(fontWeight: FontWeight.w700)),
                onTap: () => editNum(t('daily_limit'), p.dailyLimit, (v) => s.saveProfile(p.copyWith(dailyLimit: v))),
              ),
              const Divider(height: 1),
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(t('payday')),
                trailing: DropdownButton<int>(
                  value: p.payday,
                  underline: const SizedBox(),
                  items: [for (var d = 1; d <= 28; d++) DropdownMenuItem(value: d, child: Text('$d'))],
                  onChanged: (v) => s.saveProfile(p.copyWith(payday: v)),
                ),
              ),
            ]),
          ),
          SectionTitle(t('security')),
          const _SecurityCard(),
          SectionTitle(t('language')),
          Segmented(
            labels: langNames.values.toList(),
            value: langNames.keys.toList().indexOf(s.lang),
            onChanged: (i) => s.setLang(langNames.keys.elementAt(i)),
          ),
          SectionTitle(t('theme')),
          Segmented(
            labels: [t('theme_system'), t('theme_light'), t('theme_dark')],
            value: ['system', 'light', 'dark'].indexOf(p.theme).clamp(0, 2),
            onChanged: (i) => s.saveProfile(p.copyWith(theme: ['system', 'light', 'dark'][i])),
          ),
          SectionTitle(t('auto_capture')),
          // Android — уведомления Kaspi; iPhone и браузер — Apple Pay через «Команды».
          if (KaspiBridge.supported) const KaspiCard() else const _ApplePayCard(),
          const SizedBox(height: 24),
          if (s.txs.isEmpty)
            OutlinedButton.icon(onPressed: s.fillSample, icon: const Icon(Icons.auto_fix_high), label: Text(t('fill_demo'))),
          const SizedBox(height: 10),
          OutlinedButton.icon(
            style: OutlinedButton.styleFrom(foregroundColor: kRed),
            onPressed: () {
              Navigator.pop(context);
              s.logout();
            },
            icon: const Icon(Icons.logout),
            label: Text(t('logout')),
          ),
        ],
      ),
    );
  }
}

class _ApplePayCard extends StatefulWidget {
  const _ApplePayCard();
  @override
  State<_ApplePayCard> createState() => _ApplePayCardState();
}

class _ApplePayCardState extends State<_ApplePayCard> {
  String? token;
  int method = 0; // 0 — по ссылке (просто), 1 — в фоне (облако)

  @override
  void initState() {
    super.initState();
    context.read<AppState>().repo?.captureToken().then((v) {
      if (mounted) setState(() => token = v);
    });
  }

  String get appUrl {
    // В приложении для телефона ссылка ведёт на веб-версию Qalta.
    if (!kIsWeb) return 'https://qalta-6b9ce.web.app/';
    final b = Uri.base;
    return '${b.origin}${b.path}';
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final t = s.t;
    final lang = s.lang;
    final link = '$appUrl?amount=[${_v(lang, 'Amount')}]&merchant=[${_v(lang, 'Merchant')}]';
    final o = DefaultFirebaseOptions.web;
    final rest = 'https://firestore.googleapis.com/v1/projects/${o.projectId}/databases/(default)/documents/users/${s.uid}/inbox?key=${o.apiKey}';
    return QCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          const Icon(Icons.apple, size: 26),
          const SizedBox(width: 8),
          Expanded(child: Text(t('auto_capture_sub'), style: const TextStyle(fontWeight: FontWeight.w700))),
        ]),
        const SizedBox(height: 12),
        if (s.cloud) ...[
          Segmented(
            labels: [
              {'ru': 'Простой', 'kk': 'Қарапайым', 'en': 'Simple'}[lang]!,
              {'ru': 'В фоне', 'kk': 'Фонда', 'en': 'Background'}[lang]!,
            ],
            value: method,
            onChanged: (v) => setState(() => method = v),
          ),
          const SizedBox(height: 12),
        ],
        if (method == 0 || !s.cloud) ...[
          for (final step in _simpleSteps(lang)) _Step(step),
          _Copy(link, label: {'ru': 'Ссылка для действия «Открыть URL»', 'kk': '«URL ашу» әрекетіне сілтеме', 'en': 'Link for the “Open URLs” action'}[lang]!),
          const SizedBox(height: 8),
          Text(
            {
              'ru': 'Слова в [скобках] замените переменными «Сумма» и «Продавец» из «Входных данных команды». После оплаты откроется Qalta и сама запишет трату с категорией.',
              'kk': '[Жақшадағы] сөздерді «Команда кіріс деректерінен» «Сома» және «Сатушы» айнымалыларымен ауыстырыңыз. Төлемнен кейін Qalta ашылып, шығынды санатымен өзі жазады.',
              'en': 'Replace the words in [brackets] with the “Amount” and “Merchant” variables from Shortcut Input. After paying, Qalta opens and records the expense with a category.',
            }[lang]!,
            style: TextStyle(color: context.q.muted, fontSize: 12.5, height: 1.4),
          ),
        ] else ...[
          for (final step in _bgSteps(lang)) _Step(step),
          _Copy(rest, label: 'URL (POST)'),
          const SizedBox(height: 8),
          _Copy(token ?? '…', label: {'ru': 'Ваш секретный ключ (token)', 'kk': 'Құпия кілтіңіз (token)', 'en': 'Your secret key (token)'}[lang]!),
          const SizedBox(height: 8),
          _Copy(
            '{"fields": {"amount": {"stringValue": "[${_v(lang, 'Amount')}]"}, "merchant": {"stringValue": "[${_v(lang, 'Merchant')}]"}, "token": {"stringValue": "${token ?? ''}"}}}',
            label: {'ru': 'Тело запроса (JSON)', 'kk': 'Сұрау денесі (JSON)', 'en': 'Request body (JSON)'}[lang]!,
          ),
        ],
        const SizedBox(height: 12),
        OutlinedButton.icon(
          onPressed: () => s.addCaptured(Capture('8 450,00 ₸', 'Magnum')),
          icon: const Icon(Icons.play_arrow_outlined),
          label: Text({'ru': 'Проверить: тестовая оплата', 'kk': 'Тексеру: сынақ төлем', 'en': 'Test: simulate a payment'}[lang]!),
        ),
      ]),
    );
  }

  String _v(String lang, String en) => switch ((lang, en)) {
        ('ru', 'Amount') => 'Сумма',
        ('ru', 'Merchant') => 'Продавец',
        ('kk', 'Amount') => 'Сома',
        ('kk', 'Merchant') => 'Сатушы',
        _ => en,
      };

  List<String> _simpleSteps(String lang) => switch (lang) {
        'kk' => [
            'iPhone-да «Командалар» → «Автоматтандыру» → «+» ашыңыз.',
            '«Wallet» (ескі iOS-та — «Транзакция») таңдап, Wallet-тағы картаңызды (мысалы, Kaspi Gold) белгілеңіз, «Бірден іске қосу» қойыңыз.',
            '«URL ашу» әрекетін қосып, төмендегі сілтемені қойыңыз.',
          ],
        'en' => [
            'On iPhone open Shortcuts → Automation → “+”.',
            'Choose “Wallet” (“Transaction” on older iOS), pick your Wallet card (e.g. Kaspi Gold) and set “Run Immediately”.',
            'Add the “Open URLs” action and paste the link below.',
          ],
        _ => [
            'На iPhone откройте «Команды» → «Автоматизация» → «+».',
            'Выберите «Wallet» (в старых iOS — «Транзакция»), отметьте карту из Wallet (например, Kaspi Gold) и включите «Запускать сразу».',
            'Добавьте действие «Открыть URL» и вставьте ссылку ниже.',
          ],
      };

  List<String> _bgSteps(String lang) => switch (lang) {
        'kk' => [
            '«Командалар» → «Автоматтандыру» → «+» → «Wallet» (ескі iOS-та — «Транзакция»), картаны таңдап, «Бірден іске қосу».',
            '«URL мазмұнын алу» әрекетін қосыңыз. URL — төменде, әдісі — POST.',
            '«Сұрау денесі» → JSON: «fields» сөздігін жасап, ішіне amount, merchant, token қосыңыз (әрқайсысында stringValue). Мысал төменде.',
            'Qalta ашық болмаса да, төлем келесі кірген кезде пайда болады.',
          ],
        'en' => [
            'Shortcuts → Automation → “+” → “Wallet” (“Transaction” on older iOS), pick your card, “Run Immediately”.',
            'Add “Get Contents of URL”. URL is below, Method: POST.',
            'Request Body → JSON: add a “fields” dictionary with amount, merchant and token inside (each with stringValue). Example below.',
            'Payments are saved even when Qalta is closed and appear the next time you open it.',
          ],
        _ => [
            '«Команды» → «Автоматизация» → «+» → «Wallet» (в старых iOS — «Транзакция»), выберите карту и «Запускать сразу».',
            'Добавьте действие «Получить содержимое URL». URL — ниже, метод — POST.',
            'Тело запроса → JSON: создайте словарь «fields», внутри — amount, merchant и token (у каждого stringValue). Пример ниже.',
            'Оплата сохранится, даже если Qalta закрыта, и появится при следующем входе.',
          ],
      };
}

class _Step extends StatelessWidget {
  final String text;
  const _Step(this.text);
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Padding(
            padding: const EdgeInsets.only(top: 6, right: 8),
            child: Container(width: 6, height: 6, decoration: BoxDecoration(color: context.cs.primary, shape: BoxShape.circle)),
          ),
          Expanded(child: Text(text, style: const TextStyle(fontSize: 13.5, height: 1.4))),
        ]),
      );
}

class _Copy extends StatelessWidget {
  final String value;
  final String label;
  const _Copy(this.value, {required this.label});
  @override
  Widget build(BuildContext context) {
    final t = context.read<AppState>().t;
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 10, 4, 10),
      decoration: BoxDecoration(color: context.q.chip, borderRadius: BorderRadius.circular(12)),
      child: Row(children: [
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(label, style: TextStyle(color: context.q.muted, fontSize: 11.5)),
            const SizedBox(height: 3),
            SelectableText(value, style: const TextStyle(fontSize: 12.5, fontFamily: 'monospace')),
          ]),
        ),
        IconButton(
          tooltip: t('copy'),
          icon: const Icon(Icons.copy, size: 18),
          onPressed: () {
            Clipboard.setData(ClipboardData(text: value));
            ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(t('copied')), duration: const Duration(seconds: 1)));
          },
        ),
      ]),
    );
  }
}

class _SecurityCard extends StatelessWidget {
  const _SecurityCard();

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final t = s.t;
    final sec = s.security;
    final hasPin = sec?.hasPin ?? false;
    final bio = sec?.bioEnabled ?? false;
    void snack(String m) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));
    return QCard(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      child: Column(children: [
        ListTile(
          contentPadding: EdgeInsets.zero,
          leading: const Icon(Icons.pin_outlined),
          title: Text(t('pin_code')),
          subtitle: Text(hasPin ? t('pin_on') : t('pin_off')),
          trailing: Switch(
            value: hasPin,
            onChanged: (v) async {
              if (v) {
                Navigator.of(context).push(MaterialPageRoute(builder: (_) => const PinSetupScreen(fromSettings: true)));
              } else if (await confirmPin(context)) {
                await s.removePin();
              }
            },
          ),
        ),
        if (hasPin) ...[
          const Divider(height: 1),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.password),
            title: Text(t('pin_change')),
            trailing: const Icon(Icons.chevron_right),
            onTap: () async {
              final nav = Navigator.of(context);
              if (await confirmPin(context)) {
                nav.push(MaterialPageRoute(builder: (_) => const PinSetupScreen(fromSettings: true)));
              }
            },
          ),
        ],
        const Divider(height: 1),
        ListTile(
          contentPadding: EdgeInsets.zero,
          leading: Icon(bioIcon),
          title: Text(t('bio')),
          subtitle: Text(hasPin ? t('bio_sub') : t('bio_need_pin')),
          trailing: Switch(
            value: bio,
            onChanged: !hasPin
                ? null
                : (v) async {
                    if (!v) return s.disableBio();
                    if (!s.bioAvailable) return snack(t('bio_unavailable'));
                    final ok = await s.enableBio();
                    snack(ok ? t('bio_on') : t('bio_unavailable'));
                  },
          ),
        ),
      ]),
    );
  }
}
