import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../platform/kaspi.dart';
import '../services/kaspi_parser.dart';
import '../state.dart';
import '../theme.dart';

/// Тексты на трёх языках для автозаписи Kaspi.
String _k(String lang, String key) => (_texts[key]?[lang] ?? _texts[key]?['ru']) ?? key;

const _texts = <String, Map<String, String>>{
  'title': {
    'ru': 'Автозапись трат Kaspi',
    'kk': 'Kaspi шығындарын автожазу',
    'en': 'Auto-record Kaspi spending',
  },
  'sub': {
    'ru': 'Платите в Kaspi как обычно: Qalta сама запишет сумму, магазин и категорию.',
    'kk': 'Kaspi-де әдеттегідей төлеңіз: Qalta соманы, дүкенді және санатты өзі жазады.',
    'en': 'Pay with Kaspi as usual: Qalta records the amount, shop and category itself.',
  },
  'on': {'ru': 'Включено', 'kk': 'Қосулы', 'en': 'On'},
  'off': {'ru': 'Выключено', 'kk': 'Өшірулі', 'en': 'Off'},
  'enable': {'ru': 'Включить', 'kk': 'Қосу', 'en': 'Turn on'},
  'later': {'ru': 'Позже', 'kk': 'Кейін', 'en': 'Later'},
  'open_settings': {'ru': 'Открыть настройки', 'kk': 'Баптауларды ашу', 'en': 'Open settings'},
  'app_info': {'ru': 'О приложении', 'kk': 'Қолданба туралы', 'en': 'App info'},
  'access': {'ru': 'Доступ к уведомлениям', 'kk': 'Хабарламаларға рұқсат', 'en': 'Notification access'},
  'test': {'ru': 'Проверить на примере', 'kk': 'Мысалмен тексеру', 'en': 'Try an example'},
  'recent': {'ru': 'Последние уведомления Kaspi', 'kk': 'Kaspi соңғы хабарламалары', 'en': 'Recent Kaspi notifications'},
  'none': {
    'ru': 'Пока ничего не пришло. Сделайте покупку через Kaspi.',
    'kk': 'Әзірге ештеңе келген жоқ. Kaspi арқылы сатып алыңыз.',
    'en': 'Nothing yet. Make a purchase with Kaspi.',
  },
  'not_parsed': {'ru': 'не трата', 'kk': 'шығын емес', 'en': 'not a payment'},
  'step1': {
    'ru': 'Нажмите «Открыть настройки» и включите переключатель у Qalta.',
    'kk': '«Баптауларды ашу» басып, Qalta жанындағы ауыстырғышты қосыңыз.',
    'en': 'Tap “Open settings” and turn on the switch for Qalta.',
  },
  'step2': {
    'ru': 'Переключатель серый или пишет «Ограниченная настройка»? Нажмите «О приложении» → ⋮ (три точки вверху) → «Разрешить ограниченные настройки». Потом снова «Открыть настройки».',
    'kk': 'Ауыстырғыш сұр немесе «Шектелген параметр» деп тұр ма? «Қолданба туралы» → ⋮ (жоғарыдағы үш нүкте) → «Шектелген параметрлерге рұқсат беру». Содан кейін қайтадан «Баптауларды ашу».',
    'en': 'Switch is grey or says “Restricted setting”? Tap “App info” → ⋮ (three dots at the top) → “Allow restricted settings”. Then “Open settings” again.',
  },
  'step3': {
    'ru': 'В приложении Kaspi должны быть включены push-уведомления о покупках.',
    'kk': 'Kaspi қолданбасында сатып алу туралы push-хабарламалар қосулы болуы керек.',
    'en': 'Push notifications about purchases must be on in the Kaspi app.',
  },
  'privacy': {
    'ru': 'Qalta читает только уведомления Kaspi. В ваш аккаунт сохраняются только сумма, магазин и время.',
    'kk': 'Qalta тек Kaspi хабарламаларын оқиды. Аккаунтыңызға тек сома, дүкен және уақыт сақталады.',
    'en': 'Qalta reads only Kaspi notifications. Only the amount, shop and time are saved to your account.',
  },
  'done': {
    'ru': 'Готово! Следующая оплата Kaspi запишется сама.',
    'kk': 'Дайын! Келесі Kaspi төлемі өзі жазылады.',
    'en': 'Done! Your next Kaspi payment will be recorded automatically.',
  },
};

/// Окно-инструкция: как дать Qalta доступ к уведомлениям.
Future<void> showKaspiSetup(BuildContext context) => showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => const _SetupSheet(),
    );

class _SetupSheet extends StatelessWidget {
  const _SetupSheet();
  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final lang = s.lang;
    Widget step(int n, String key) => Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            CircleAvatar(
              radius: 12,
              backgroundColor: context.cs.primary,
              child: Text('$n', style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w800)),
            ),
            const SizedBox(width: 10),
            Expanded(child: Text(_k(lang, key), style: const TextStyle(fontSize: 14, height: 1.4))),
          ]),
        );
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
          Text(_k(lang, 'title'), style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
          const SizedBox(height: 6),
          Text(_k(lang, 'sub'), style: TextStyle(color: context.q.muted, height: 1.4)),
          const SizedBox(height: 16),
          if (s.kaspiOn)
            _Status(on: true, text: _k(lang, 'done'))
          else ...[
            step(1, 'step1'),
            step(2, 'step2'),
            step(3, 'step3'),
          ],
          const SizedBox(height: 4),
          Row(children: [
            Icon(Icons.lock_outline, size: 16, color: context.q.muted),
            const SizedBox(width: 6),
            Expanded(child: Text(_k(lang, 'privacy'), style: TextStyle(color: context.q.muted, fontSize: 12.5))),
          ]),
          const SizedBox(height: 16),
          if (!s.kaspiOn) ...[
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: KaspiBridge.openSettings,
                icon: const Icon(Icons.notifications_active_outlined),
                label: Text(_k(lang, 'open_settings')),
              ),
            ),
            const SizedBox(height: 8),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: KaspiBridge.openAppInfo,
                icon: const Icon(Icons.info_outline),
                label: Text(_k(lang, 'app_info')),
              ),
            ),
          ] else
            SizedBox(
              width: double.infinity,
              child: FilledButton(onPressed: () => Navigator.pop(context), child: const Text('OK')),
            ),
        ]),
      ),
    );
  }
}

class _Status extends StatelessWidget {
  final bool on;
  final String text;
  const _Status({required this.on, required this.text});
  @override
  Widget build(BuildContext context) => Row(children: [
        Icon(on ? Icons.check_circle : Icons.radio_button_unchecked, color: on ? kGreen : context.q.muted, size: 20),
        const SizedBox(width: 8),
        Expanded(
          child: Text(text, style: TextStyle(fontWeight: FontWeight.w700, color: on ? kGreen : context.q.muted)),
        ),
      ]);
}

/// Карточка в «Настройках».
class KaspiCard extends StatefulWidget {
  const KaspiCard({super.key});
  @override
  State<KaspiCard> createState() => _KaspiCardState();
}

class _KaspiCardState extends State<KaspiCard> {
  List<Map<String, dynamic>> recent = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final s = context.read<AppState>();
    await s.refreshKaspi();
    await s.drainKaspi();
    final r = await KaspiBridge.recent();
    if (mounted) setState(() => recent = r);
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final lang = s.lang;
    return QCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          const Icon(Icons.notifications_active_outlined, size: 24),
          const SizedBox(width: 8),
          Expanded(child: Text(_k(lang, 'title'), style: const TextStyle(fontWeight: FontWeight.w700))),
        ]),
        const SizedBox(height: 6),
        Text(_k(lang, 'sub'), style: TextStyle(color: context.q.muted, fontSize: 12.5, height: 1.4)),
        const SizedBox(height: 10),
        _Status(on: s.kaspiOn, text: '${_k(lang, 'access')}: ${_k(lang, s.kaspiOn ? 'on' : 'off')}'),
        const SizedBox(height: 10),
        Wrap(spacing: 8, runSpacing: 8, children: [
          if (!s.kaspiOn)
            FilledButton(onPressed: () => showKaspiSetup(context), child: Text(_k(lang, 'enable'))),
          if (s.kaspiOn)
            OutlinedButton(onPressed: KaspiBridge.openSettings, child: Text(_k(lang, 'access'))),
          OutlinedButton(
            onPressed: () {
              final p = parseBankPush('Kaspi.kz', 'Покупка 2 450 ₸ Coffee Boom. Доступно 48 000 ₸')!;
              s.addCaptured(Capture(p.amount.toString(), p.merchant, source: 'kaspi'));
            },
            child: Text(_k(lang, 'test')),
          ),
        ]),
        const SizedBox(height: 12),
        Row(children: [
          Expanded(child: Text(_k(lang, 'recent'), style: TextStyle(color: context.q.muted, fontSize: 12.5))),
          IconButton(onPressed: _load, icon: const Icon(Icons.refresh, size: 18), visualDensity: VisualDensity.compact),
        ]),
        if (recent.isEmpty)
          Text(_k(lang, 'none'), style: TextStyle(color: context.q.muted, fontSize: 12.5))
        else
          for (final n in recent.take(5)) _RecentRow(n, notParsed: _k(lang, 'not_parsed')),
      ]),
    );
  }
}

class _RecentRow extends StatelessWidget {
  final Map<String, dynamic> n;
  final String notParsed;
  const _RecentRow(this.n, {required this.notParsed});
  @override
  Widget build(BuildContext context) {
    final title = '${n['title'] ?? ''}';
    final text = '${n['text'] ?? ''}';
    final p = parseBankPush(title, text);
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Icon(p == null ? Icons.remove_circle_outline : Icons.check_circle_outline,
            size: 16, color: p == null ? context.q.muted : kGreen),
        const SizedBox(width: 6),
        Expanded(
          child: SelectableText(
            '$title · $text\n${p == null ? notParsed : '${p.merchant} ${money(p.income ? p.amount : -p.amount, sign: p.income)}'}',
            style: const TextStyle(fontSize: 12, height: 1.35),
          ),
        ),
      ]),
    );
  }
}

/// Подсказка на главном экране (Android), пока автозапись не включена.
class KaspiBanner extends StatefulWidget {
  const KaspiBanner({super.key});
  @override
  State<KaspiBanner> createState() => _KaspiBannerState();
}

class _KaspiBannerState extends State<KaspiBanner> {
  static const _key = 'qalta.kaspiBannerHidden';

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    if (!KaspiBridge.supported || s.kaspiOn || (s.prefs.getBool(_key) ?? false)) return const SizedBox.shrink();
    final lang = s.lang;
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: QCard(
        onTap: () => showKaspiSetup(context),
        child: Row(children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(color: context.q.tipBg, borderRadius: BorderRadius.circular(14)),
            child: const Icon(Icons.bolt, color: kAmber),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(_k(lang, 'title'), style: const TextStyle(fontWeight: FontWeight.w800)),
              const SizedBox(height: 2),
              Text(_k(lang, 'sub'), style: TextStyle(color: context.q.muted, fontSize: 12.5, height: 1.3)),
            ]),
          ),
          IconButton(
            tooltip: _k(lang, 'later'),
            icon: const Icon(Icons.close, size: 18),
            onPressed: () async {
              await s.prefs.setBool(_key, true);
              setState(() {});
            },
          ),
        ]),
      ),
    );
  }
}
