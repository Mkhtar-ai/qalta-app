import 'dart:convert';

import 'package:firebase_ai/firebase_ai.dart';

import '../l10n.dart';
import '../models.dart';
import '../theme.dart';
import 'categorizer.dart';
import 'insights.dart';
import 'kaspi_parser.dart';
import 'product_link.dart';
import '../platform/http_fetch.dart';

/// Основная модель: Gemini 4 Hydrogen — умнее 3.8 Flash и не требует привязки карты
/// (Firebase AI Logic, Gemini Developer API). Если Google переименует модели, поменяйте эту строку.
const kGeminiModel = 'gemini-4-hydrogen';

/// Запасные модели, если основная перегружена, недоступна или исчерпан лимит.
const kGeminiFallbackModels = ['gemini-3.8-flash', 'gemini-3.5-flash-lite'];

/// Быстрая модель для мелких задач (категория покупки, разбор уведомления банка).
const kGeminiFastModel = 'gemini-3.8-flash';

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

  GenerativeModel _model({String? system, List<Tool>? tools, GenerationConfig? cfg, String model = kGeminiModel}) =>
      FirebaseAI.googleAI().generativeModel(
        model: model,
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
    final hist = <Content>[];
    for (final m in history.where((m) => m.text.isNotEmpty).toList().reversed.take(12).toList().reversed) {
      hist.add(m.fromUser ? Content.text(m.text) : Content.model([TextPart(m.text)]));
    }
    // История должна начинаться с сообщения пользователя.
    while (hist.isNotEmpty && hist.first.role == 'model') {
      hist.removeAt(0);
    }
    // Сначала умная модель (с коротким «обдумыванием», чтобы не ждать минуту),
    // при перегрузке — один повтор, при долгом ответе или ошибке — быстрые запасные модели.
    final plan = <(String, Duration)>[
      (kGeminiModel, const Duration(seconds: 45)),
      for (final m in kGeminiFallbackModels) (m, const Duration(seconds: 25)),
    ];
    Object? lastError;
    var retriedBusy = false;
    for (var i = 0; i < plan.length; i++) {
      final (model, limit) = plan[i];
      try {
        final cfg = model == kGeminiModel
            ? GenerationConfig(thinkingConfig: ThinkingConfig.withThinkingLevel(ThinkingLevel.low))
            : null;
        final chat = _model(system: system, model: model, cfg: cfg).startChat(history: List.of(hist));
        final r = await chat.sendMessage(Content.text(question)).timeout(limit);
        return (r.text ?? '').trim();
      } catch (e) {
        lastError = e;
        final busy = RegExp(r'overload|503|unavailable|429|exhausted', caseSensitive: false).hasMatch('$e');
        if (busy && !retriedBusy) {
          retriedBusy = true;
          await Future<void>.delayed(const Duration(milliseconds: 1500));
          i--; // ещё раз ту же модель
        }
      }
    }
    throw AiUnavailable('$lastError');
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
    final r = await _generateWithFallback('Give ONE short personal finance tip (max 2 sentences, in ${_langName(lang)}) '
        'for this student based on their data. Mention concrete numbers in ₸. No greeting.\n\n${s.contextForAi()}');
    return r?.trim();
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
      final r = await _model(cfg: GenerationConfig(temperature: 0), model: kGeminiFastModel).generateContent([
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

  /// Ищет товар и его цену по ссылке (или по тексту «Поделиться» из приложения магазина).
  /// 1) На телефоне — читает магазин напрямую (Kaspi: официальный список предложений, другие — разметку страницы).
  /// 2) Если не вышло или это веб-версия — спрашивает Gemini (страница + поиск Google).
  /// Бросает [BadProductLink], если в тексте нет ссылки.
  Future<PriceResult> findPrice(String input) async {
    final link = parseProductLink(input);
    if (link == null) throw const BadProductLink();
    var title = '';
    var price = 0.0;
    var image = '';
    var url = link.url;
    var kaspiId = link.kaspiId;

    if (canFetchStores) {
      final page = await httpGet(link.url);
      if (page != null) {
        url = page.finalUrl;
        if (kaspiId == null && link.isKaspi) kaspiId = parseProductLink(page.finalUrl)?.kaspiId;
        final r = parseProductHtml(page.body, baseUrl: page.finalUrl);
        title = r.title;
        price = r.price;
        image = r.image;
      }
      if (kaspiId != null) {
        final body = await httpPostJson(
          'https://kaspi.kz/yml/offer-view/offers/$kaspiId',
          jsonEncode({'cityId': '750000000', 'id': kaspiId, 'limit': 64, 'page': 0, 'sortOption': 'PRICE'}),
          headers: {'Referer': 'https://kaspi.kz/shop/p/$kaspiId/'},
        );
        if (body != null) {
          final k = parseKaspiOffers(body);
          if (k.price > 0) price = k.price; // самая низкая цена среди продавцов
          if (title.isEmpty) title = k.title;
        }
      }
    }

    var approx = false;
    String? error;
    if (price <= 0 && online) {
      final hint = title.isNotEmpty ? title : link.titleHint;
      final ai = await _priceFromAi(url, link.store, hint);
      if (ai.price > 0) {
        price = ai.price;
        approx = ai.approx;
      }
      if (title.isEmpty) title = ai.title;
      if (image.isEmpty) image = ai.image;
      error = ai.error;
    } else if (image.isEmpty && online) {
      // Цену взяли с сайта, а фото нет — спросим только фото.
      final r = await _generateWithFallback(
          'Open this product page from ${link.store}: $url\n'
          'Find the direct URL of the main product photo (a .jpg/.png/.webp image file on the store CDN). '
          'Reply ONLY with JSON like {"title":"...","image":"https://..."}.',
          tools: [Tool.urlContext(), Tool.googleSearch()]);
      image = parseAiPriceJson(r ?? '')?.image ?? '';
    }
    if (title.isEmpty) title = link.titleHint;
    return PriceResult(
        title: title, price: price, store: link.store, url: url, image: image, approx: approx, error: error);
  }

  /// Несколько попыток по очереди: страница + поиск → только поиск → только страница →
  /// оценка по знаниям модели (помечается как «примерно»). Ошибка одной попытки не ломает остальные.
  Future<({String title, double price, String image, bool approx, String? error})> _priceFromAi(
      String url, String store, String hint) async {
    final about = hint.isEmpty ? '' : 'The product is probably: "$hint".\n';
    const answer = 'Reply ONLY with JSON like {"title":"...","price":123456,"image":"https://..."} '
        '(price in KZT, a number; image = direct URL of the main product photo from the store page or CDN, '
        'or "" if you do not have a real one — never invent a URL). '
        'If you cannot find the price, reply {"title":"<product name if known>","price":0,"image":""}.';
    final pagePrompt = 'Open this product page from the online store $store (Kazakhstan): $url\n$about'
        'Find the product name and its CURRENT price in Kazakhstani tenge (KZT). '
        'If the page cannot be opened, search Google for this exact product on $store and use the price shown there. $answer';
    String searchPrompt(String h) => 'Search Google for the current price of "$h" on $store in Kazakhstan (store page: $url). '
        'Use the price in tenge (KZT) from $store if found, otherwise the typical price in other Kazakhstan stores. $answer';

    var name = '';
    var img = '';
    String? lastError;
    Future<({String title, double price, String image})?> tryAsk(String prompt, List<Tool>? tools) async {
      final r = await _generateWithFallback(prompt, tools: tools, onError: (e) => lastError = e);
      if (r == null) return null;
      final j = parseAiPriceJson(r);
      if (j != null && name.isEmpty && j.title.isNotEmpty) name = j.title;
      if (j != null && img.isEmpty) img = j.image;
      return j;
    }

    final attempts = <(String, List<Tool>?)>[
      (pagePrompt, [Tool.urlContext(), Tool.googleSearch()]),
      if (hint.isNotEmpty) (searchPrompt(hint), [Tool.googleSearch()]),
      (pagePrompt, [Tool.urlContext()]),
    ];
    final clock = Stopwatch()..start();
    for (final (prompt, tools) in attempts) {
      if (clock.elapsed > const Duration(seconds: 50)) break; // не держим человека дольше минуты
      final j = await tryAsk(prompt, tools);
      if (j != null && j.price > 0) {
        return (title: j.title.isEmpty ? name : j.title, price: j.price, image: img, approx: false, error: null);
      }
    }
    // Последний вариант — оценка без интернета, по знаниям модели.
    final h = hint.isNotEmpty ? hint : name;
    if (h.isNotEmpty) {
      final j = await tryAsk(
          'What is the usual retail price in Kazakhstan, in tenge (KZT), of this product: "$h" (sold on $store, $url)? '
          'Give your best realistic estimate. $answer',
          null);
      if (j != null && j.price > 0) return (title: name.isEmpty ? h : name, price: j.price, image: img, approx: true, error: null);
    }
    return (title: name, price: 0.0, image: img, approx: false, error: lastError);
  }

  /// Запрос к Gemini с повтором: если модель перегружена или упала,
  /// ждём немного и пробуем ещё раз, потом — запасные модели.
  Future<String?> _generateWithFallback(String prompt,
      {List<Tool>? tools, void Function(String error)? onError}) async {
    final models = [kGeminiModel, ...kGeminiFallbackModels];
    var retriedBusy = false;
    for (var i = 0; i < models.length; i++) {
      final model = models[i];
      try {
        final cfg = model == kGeminiModel
            ? GenerationConfig(thinkingConfig: ThinkingConfig.withThinkingLevel(ThinkingLevel.low))
            : null;
        final r = await _model(tools: tools, model: model, cfg: cfg)
            .generateContent([Content.text(prompt)]).timeout(Duration(seconds: model == kGeminiModel ? 35 : 25));
        return r.text ?? '';
      } catch (e) {
        onError?.call('$e');
        final busy = RegExp(r'overload|503|unavailable|429|exhausted', caseSensitive: false).hasMatch('$e');
        if (busy && !retriedBusy) {
          retriedBusy = true;
          await Future<void>.delayed(const Duration(milliseconds: 1500));
          i--;
        }
      }
    }
    return null;
  }

  // ---------- Уведомление банка незнакомого формата ----------

  /// Правила не поняли текст, но в нём есть сумма в тенге — спрашиваем ИИ.
  Future<BankPush?> parseBankPushAi(String title, String text) async {
    if (!online) return null;
    try {
      final r = await _model(cfg: GenerationConfig(temperature: 0), model: kGeminiFastModel).generateContent([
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

class PriceResult {
  final String title;
  final double price;
  final String store;
  final String url;
  /// Ссылка на фото товара или ''.
  final String image;
  /// Цена — оценка ИИ, а не с сайта магазина.
  final bool approx;
  /// Текст ошибки ИИ (для диагностики), если цену не нашли.
  final String? error;
  const PriceResult(
      {required this.title,
      required this.price,
      required this.store,
      required this.url,
      this.image = '',
      this.approx = false,
      this.error});
  bool get hasPrice => price > 0;
}

class BadProductLink implements Exception {
  const BadProductLink();
  @override
  String toString() => 'no link';
}

/// ИИ не ответил (перегрузка, долгий ответ, нет сети).
class AiUnavailable implements Exception {
  final String details;
  const AiUnavailable(this.details);
  @override
  String toString() => details;
}
