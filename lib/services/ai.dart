import 'dart:convert';

import 'package:firebase_ai/firebase_ai.dart';

import '../l10n.dart';
import '../models.dart';
import '../theme.dart';
import 'categorizer.dart';
import 'insights.dart';
import 'kaspi_parser.dart';

/// Модель Gemini, бесплатная на плане Spark (Firebase AI Logic, Gemini Developer API).
/// Если Google переименует модели, поменяйте только эту строку.
const kGeminiModel = 'gemini-3.8-flash';

/// ИИ-часть приложения. Если Firebase не подключён (демо-режим),
/// отвечает простыми правилами по вашим же данным.
class Ai {
  final bool online;
  Ai({required this.online});

  String _langName(String l) => switch (l) {
        'kk' => 'Kazakh',
        'en' => 'English',
        _ => 'Russian',
      };

  GenerativeModel _model({String? system, List<Tool>? tools, GenerationConfig? cfg}) =>
      FirebaseAI.googleAI().generativeModel(
        model: kGeminiModel,
        systemInstruction: system == null ? null : Content.system(system),
        tools: tools,
        generationConfig: cfg,
      );

  // ---------- ИИ-чат ----------

  Future<String> answer({
    required List<ChatMsg> history,
    required String question,
    required Stats stats,
    required String lang,
  }) async {
    if (!online) return _offlineAnswer(question, stats, lang);
    final system = '''
You are Qalta, a friendly personal finance advisor inside a budgeting app for students in Kazakhstan.
Always answer in ${_langName(lang)}. Use tenge (₸) and format numbers with spaces (e.g. 18 300 ₸).
Answer ONLY from the user's real data below; if data is missing, say so and suggest what to add.
Be short and concrete: 2–5 sentences, at most a short list. Give one practical tip when relevant.
Do not give investment advice about specific stocks or crypto. Category keys: food=groceries, cafe, transport, fun=leisure, clothes, phone=mobile/internet, health, home=housing, study, other; incomes: stipend, salary, transfer, other_income.

USER DATA:
${stats.contextForAi()}''';
    final model = _model(system: system);
    final hist = <Content>[];
    for (final m in history.where((m) => m.text.isNotEmpty).toList().reversed.take(12).toList().reversed) {
      hist.add(m.fromUser ? Content.text(m.text) : Content.model([TextPart(m.text)]));
    }
    // История должна начинаться с сообщения пользователя.
    while (hist.isNotEmpty && hist.first.role == 'model') {
      hist.removeAt(0);
    }
    final chat = model.startChat(history: hist);
    final r = await chat.sendMessage(Content.text(question));
    return (r.text ?? '').trim();
  }

  String _offlineAnswer(String q, Stats s, String lang) {
    final l = q.toLowerCase();
    final month = s.thisMonth;
    // «Сколько потратил на кафе / продукты / ...»
    for (final c in expenseCats) {
      final name = tr(lang, 'cat_${c.key}').toLowerCase();
      final ru = tr('ru', 'cat_${c.key}').toLowerCase();
      final stem = ru.length > 4 ? ru.substring(0, ru.length - 1) : ru;
      if (l.contains(name) || l.contains(stem) || l.contains(c.key)) {
        final sum = Stats.sumExp(month.where((t) => t.category == c.key));
        final total = s.monthExpense;
        final pct = total == 0 ? 0 : (sum / total * 100).round();
        final top = s.topMerchants(c.key).entries.map((e) => '${e.key} — ${money(e.value)}').join('; ');
        return switch (lang) {
          'kk' => 'Осы айда «${tr(lang, 'cat_${c.key}')}» санатына ${money(sum)} кетті, бұл барлық шығынның $pct%. ${top.isEmpty ? '' : 'Ең көбі: $top.'}',
          'en' => 'This month you spent ${money(sum)} on ${tr(lang, 'cat_${c.key}')}, $pct% of all expenses. ${top.isEmpty ? '' : 'Top: $top.'}',
          _ => 'В этом месяце на «${tr(lang, 'cat_${c.key}')}» ушло ${money(sum)} — это $pct% всех расходов. ${top.isEmpty ? '' : 'Больше всего: $top.'}',
        };
      }
    }
    if (l.contains('цел') || l.contains('мақсат') || l.contains('goal') || l.contains('накоп')) {
      final g = s.goals.isEmpty ? null : s.goals.first;
      if (g == null) {
        return switch (lang) {
          'kk' => 'Сізде әлі мақсат жоқ. «Мақсаттар» бөлімінде қосыңыз — айына қанша салу керегін есептеймін.',
          'en' => "You don't have goals yet. Add one in Goals and I'll calculate the monthly amount.",
          _ => 'Целей пока нет. Добавьте цель во вкладке «Цели» — я посчитаю, сколько откладывать в месяц.',
        };
      }
      return switch (lang) {
        'kk' => '«${g.title}» үшін тағы ${money(g.left)} керек. Мерзімге үлгеру үшін айына ${money(g.perMonth)} немесе күніне ${money(g.perDay)} салыңыз.',
        'en' => 'For “${g.title}” you need ${money(g.left)} more. Put aside ${money(g.perMonth)} a month or ${money(g.perDay)} a day to make it.',
        _ => 'На «${g.title}» осталось накопить ${money(g.left)}. Чтобы успеть к сроку, откладывайте ${money(g.perMonth)} в месяц или ${money(g.perDay)} в день.',
      };
    }
    if (l.contains('стипенд') || l.contains('прогноз') || l.contains('болжам') || l.contains('payday') || l.contains('forecast')) {
      return switch (lang) {
        'kk' => 'Стипендияға дейін ${s.daysToPayday} күн қалды, балансыңыз ${money(s.balance)}. Күніне ${money(s.canSpendPerDay)}-ден аспай жұмсасаңыз, жетеді.',
        'en' => '${s.daysToPayday} days until payday and your balance is ${money(s.balance)}. Keep spending under ${money(s.canSpendPerDay)} a day and you will be fine.',
        _ => 'До стипендии ${s.daysToPayday} дн., на балансе ${money(s.balance)}. Если тратить не больше ${money(s.canSpendPerDay)} в день, денег хватит.',
      };
    }
    return '${s.tip(lang)}\n\n${switch (lang) {
      'kk' => '(Демо-режим: толық ЖИ-кеңесші Firebase қосылғаннан кейін жұмыс істейді.)',
      'en' => '(Demo mode: the full AI advisor works after Firebase is connected.)',
      _ => '(Демо-режим: полноценный ИИ-советник заработает после подключения Firebase.)',
    }}';
  }

  // ---------- Совет дня на главной ----------

  Future<String?> dailyTip(Stats s, String lang) async {
    if (!online || s.txs.length < 3) return null;
    final r = await _model().generateContent([
      Content.text('Give ONE short personal finance tip (max 2 sentences, in ${_langName(lang)}) '
          'for this student based on their data. Mention concrete numbers in ₸. No greeting.\n\n${s.contextForAi()}'),
    ]);
    return r.text?.trim();
  }

  // ---------- Автокатегория ----------

  Future<String> categorize(String title, {bool income = false}) async {
    if (income) {
      final l = title.toLowerCase();
      if (l.contains('стипенд') || l.contains('stipend')) return 'stipend';
      if (l.contains('зарплат') || l.contains('salary') || l.contains('жалақы')) return 'salary';
      if (l.contains('перевод') || l.contains('transfer') || l.contains('аударым')) return 'transfer';
      return 'other_income';
    }
    final byRule = categorizeByRules(title);
    if (byRule != null) return byRule;
    if (!online || title.trim().isEmpty) return 'other';
    try {
      final keys = expenseCats.map((c) => c.key).join(', ');
      final r = await _model(cfg: GenerationConfig(temperature: 0)).generateContent([
        Content.text('A payment in Kazakhstan was made at merchant "$title". '
            'Which spending category fits best? Answer with exactly one key from: $keys.'),
      ]).timeout(const Duration(seconds: 8));
      final a = (r.text ?? '').trim().toLowerCase();
      return expenseCats.map((c) => c.key).firstWhere((k) => a.contains(k), orElse: () => 'other');
    } catch (_) {
      return 'other';
    }
  }

  // ---------- Цена товара по ссылке ----------

  /// Возвращает (название, цена) или null.
  Future<(String, double)?> findPrice(String url) async {
    if (!online) return null;
    final model = _model(tools: [Tool.urlContext(), Tool.googleSearch()]);
    final r = await model.generateContent([
      Content.text('Open this online store product page: $url\n'
          'Find the product name and its CURRENT price in Kazakhstani tenge (KZT). '
          'If the page cannot be opened, search the web for this exact product in the same store. '
          'Reply ONLY with JSON like {"title":"...","price":123456}. '
          'If you cannot find the price, reply {"title":"","price":0}.'),
    ]);
    final text = r.text ?? '';
    final m = RegExp(r'\{[^{}]*\}').firstMatch(text);
    if (m == null) return null;
    try {
      final j = jsonDecode(m.group(0)!) as Map<String, dynamic>;
      final price = (j['price'] is num)
          ? (j['price'] as num).toDouble()
          : parseAmount('${j['price']}') ?? 0;
      if (price <= 0) return null;
      return ((j['title'] as String?) ?? '', price);
    } catch (_) {
      return null;
    }
  }

  // ---------- Уведомление банка незнакомого формата ----------

  /// Правила не поняли текст, но в нём есть сумма в тенге — спрашиваем ИИ.
  Future<BankPush?> parseBankPushAi(String title, String text) async {
    if (!online) return null;
    try {
      final r = await _model(cfg: GenerationConfig(temperature: 0)).generateContent([
        Content.text('This is a push notification from a Kazakhstan bank app (Kaspi).\n'
            'Title: "$title"\nText: "$text"\n'
            'Is it a completed card payment/purchase/outgoing transfer (expense), money received (income), '
            'or something else (ad, code, balance, declined) (ignore)? '
            'Reply ONLY with JSON like {"type":"expense","amount":1500,"merchant":"Magnum"}. '
            'amount = the payment amount in tenge (not the balance). merchant = shop or person, short.'),
      ]).timeout(const Duration(seconds: 8));
      final m = RegExp(r'\{[^{}]*\}').firstMatch(r.text ?? '');
      if (m == null) return null;
      final j = jsonDecode(m.group(0)!) as Map<String, dynamic>;
      final type = '${j['type']}';
      if (type != 'expense' && type != 'income') return null;
      final amount = j['amount'] is num ? (j['amount'] as num).toDouble() : parseAmount('${j['amount']}');
      if (amount == null || amount <= 0) return null;
      final merchant = '${j['merchant'] ?? ''}'.trim();
      return BankPush(amount, merchant.isEmpty ? 'Kaspi' : merchant, income: type == 'income');
    } catch (_) {
      return null;
    }
  }
}
