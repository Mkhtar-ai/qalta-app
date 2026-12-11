import 'dart:convert';

/// Ссылка на товар, вытащенная из того, что вставил пользователь.
/// Из приложений магазинов (Kaspi, Wildberries, Ozon…) по кнопке «Поделиться»
/// приходит не голая ссылка, а текст вида
/// «Посмотрите, что я нашёл на Kaspi.kz: Наушники Apple AirPods Pro 2 https://kaspi.kz/shop/p/…».
class ProductLink {
  /// Чистая ссылка (без рекламных параметров).
  final String url;
  /// Домен без www и m. (kaspi.kz, technodom.kz…).
  final String host;
  /// Понятное имя магазина (Kaspi.kz, Technodom…).
  final String store;
  /// Номер товара в Kaspi, если удалось найти.
  final String? kaspiId;
  /// Подсказка, что это за товар: из текста рядом со ссылкой или из адреса.
  final String titleHint;

  const ProductLink({
    required this.url,
    required this.host,
    required this.store,
    required this.titleHint,
    this.kaspiId,
  });

  bool get isKaspi => host == 'kaspi.kz' || host.endsWith('.kaspi.kz');

  @override
  String toString() => 'ProductLink($store, $url, kaspiId=$kaspiId, hint="$titleHint")';
}

const _stores = <String, String>{
  'kaspi.kz': 'Kaspi.kz',
  'technodom.kz': 'Technodom',
  'sulpak.kz': 'Sulpak',
  'mechta.kz': 'Mechta',
  'alser.kz': 'Alser',
  'shop.kz': 'Shop.kz',
  'evrika.com': 'Evrika',
  'wildberries.kz': 'Wildberries',
  'wildberries.ru': 'Wildberries',
  'wb.ru': 'Wildberries',
  'ozon.kz': 'Ozon',
  'ozon.ru': 'Ozon',
  'halykmarket.kz': 'Halyk Market',
  'forte.kz': 'ForteMarket',
  'flip.kz': 'Flip.kz',
  'marwin.kz': 'Marwin',
  'lamoda.kz': 'Lamoda',
  'aliexpress.ru': 'AliExpress',
  'aliexpress.com': 'AliExpress',
  'apple.com': 'Apple',
};

final _urlRe = RegExp(r'''(?:https?://|www\.)[^\s<>"'«»]+''', caseSensitive: false);
// Голый домен без https:// («kaspi.kz/shop/p/...»).
final _bareRe = RegExp(r'''\b(?:[a-z0-9-]+\.)+(?:kz|ru|com|net|shop|store)/[^\s<>"'«»]*''', caseSensitive: false);

/// Рекламные/служебные параметры, которые только мешают.
const _junkParams = {
  'ref', 'utm_source', 'utm_medium', 'utm_campaign', 'utm_content', 'utm_term',
  'fbclid', 'gclid', 'gbraid', 'wbraid', 'yclid', 'shared', 'share', 'sharedfrom', 'from', 'srsltid', 'source',
};

/// Находит ссылку на товар в произвольном тексте. null — ссылки нет.
ProductLink? parseProductLink(String input) {
  final text = input.trim();
  if (text.isEmpty) return null;
  var m = _urlRe.firstMatch(text);
  m ??= _bareRe.firstMatch(text);
  if (m == null) return null;

  var raw = m.group(0)!;
  // Хвостовая пунктуация из текста: «…/113677582/).», «…!»
  raw = raw.replaceFirst(RegExp(r'[).,;:!?\]}…]+$'), '');
  if (!raw.toLowerCase().startsWith('http')) raw = 'https://$raw';

  Uri uri;
  try {
    uri = Uri.parse(raw);
  } catch (_) {
    return null;
  }
  if (uri.host.isEmpty || !uri.host.contains('.')) return null;

  var host = uri.host.toLowerCase();
  host = host.replaceFirst(RegExp(r'^(www|m|mobile|l|link)\.'), '');

  final store = _storeName(host);
  final kaspiId = (host == 'kaspi.kz' || host.endsWith('.kaspi.kz')) ? _kaspiId(uri) : null;

  // Чистим параметры, но для Kaspi оставляем город (c=750000000).
  final params = Map.of(uri.queryParameters)
    ..removeWhere((k, _) => _junkParams.contains(k.toLowerCase()) || k.toLowerCase().startsWith('utm_'));
  final clean = Uri(
    scheme: 'https',
    host: uri.host,
    path: uri.path,
    queryParameters: params.isEmpty ? null : params,
  ).toString();

  // Подсказка названия: сначала текст вокруг ссылки, потом адрес страницы.
  var hint = ('${text.substring(0, m.start)} ${text.substring(m.end)}')
      .replaceAll(RegExp(r'посмотр[а-яё]*[^:\n]*?(на|в)\s+[\w.]+\s*:?', caseSensitive: false), ' ')
      .replaceAll(RegExp(r'(смотри|глянь|look at this|check this out)[^:\n]*:?', caseSensitive: false), ' ')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();
  hint = hint.replaceAll(RegExp(r'^[\s:,.\-–—]+|[\s:,.\-–—]+$'), '');
  hint = cleanProductTitle(hint);
  if (hint.length < 3 || hint.length > 160) hint = _titleFromPath(uri);

  return ProductLink(url: clean, host: host, store: store, kaspiId: kaspiId, titleHint: hint);
}

String _storeName(String host) {
  for (final e in _stores.entries) {
    if (host == e.key || host.endsWith('.${e.key}')) return e.value;
  }
  final first = host.split('.').first;
  return first.isEmpty ? host : first[0].toUpperCase() + first.substring(1);
}

/// kaspi.kz/shop/p/apple-airpods-pro-2-belyi-113677582/  → 113677582
/// kaspi.kz/shop/p/113677582/ , ...?productId=113677582 , ...?id=113677582
String? _kaspiId(Uri uri) {
  for (final k in ['productId', 'productCode', 'id', 'masterSku']) {
    final v = uri.queryParameters[k];
    if (v != null && RegExp(r'^\d{5,}$').hasMatch(v)) return v;
  }
  final segs = uri.pathSegments.where((s) => s.isNotEmpty).toList();
  final p = segs.indexOf('p');
  final candidates = p >= 0 && p + 1 < segs.length ? [segs[p + 1]] : segs.reversed.toList();
  for (final s in candidates) {
    final m = RegExp(r'(?:^|-)(\d{5,})$').firstMatch(s);
    if (m != null) return m.group(1);
  }
  return null;
}

/// «apple-airpods-pro-2-belyi-113677582» → «Apple airpods pro 2 belyi»
String _titleFromPath(Uri uri) {
  final segs = uri.pathSegments.where((s) => s.isNotEmpty).toList();
  String best = '';
  for (final s in segs) {
    final d = Uri.decodeComponent(s).replaceAll(RegExp(r'\.(html?|php|aspx)$'), '');
    if (d.contains('-') && d.length > best.length) best = d;
  }
  if (best.isEmpty) return '';
  var words = best.split(RegExp(r'[-_]+')).where((w) => w.isNotEmpty).toList();
  // Номер товара в конце не нужен.
  while (words.isNotEmpty && RegExp(r'^\d{5,}$').hasMatch(words.last)) {
    words.removeLast();
  }
  final t = words.join(' ');
  return t.isEmpty ? '' : t[0].toUpperCase() + t.substring(1);
}

// ---------------- Разбор ответа магазина ----------------

/// Название, цена и фото со страницы товара (JSON-LD, Open Graph, микроразметка).
({String title, double price, String image}) parseProductHtml(String html, {String baseUrl = ''}) {
  var title = '';
  var price = 0.0;
  var image = '';

  for (final m in RegExp(r'<script[^>]+application/ld\+json[^>]*>([\s\S]*?)</script>', caseSensitive: false)
      .allMatches(html)) {
    try {
      final r = _findLdProduct(jsonDecode(m.group(1)!.trim()));
      if (r != null) {
        if (title.isEmpty) title = r.title;
        if (price <= 0) price = r.price;
        if (image.isEmpty) image = r.image;
      }
    } catch (_) {}
    if (title.isNotEmpty && price > 0) break;
  }

  if (title.isEmpty) {
    title = _meta(html, 'og:title') ?? _tag(html, 'title') ?? '';
  }
  if (price <= 0) {
    final p = _meta(html, 'product:price:amount') ??
        _meta(html, 'og:price:amount') ??
        RegExp(r'''itemprop=["']price["'][^>]*content=["']([^"']+)''', caseSensitive: false)
            .firstMatch(html)
            ?.group(1) ??
        RegExp(r'''content=["']([^"']+)["'][^>]*itemprop=["']price["']''', caseSensitive: false)
            .firstMatch(html)
            ?.group(1);
    price = _num(p);
  }
  if (image.isEmpty) {
    image = _meta(html, 'og:image:secure_url') ??
        _meta(html, 'og:image') ??
        _meta(html, 'twitter:image') ??
        RegExp(r'''itemprop=["']image["'][^>]*(?:content|src)=["']([^"']+)''', caseSensitive: false)
            .firstMatch(html)
            ?.group(1) ??
        '';
  }
  return (title: _clean(title), price: price, image: absoluteImageUrl(image, baseUrl));
}

/// Делает ссылку на картинку полной (https://…), пустая строка — если это не картинка-ссылка.
String absoluteImageUrl(String src, [String base = '']) {
  var u = decodeHtmlEntities(src.trim());
  if (u.isEmpty) return '';
  if (u.startsWith('//')) u = 'https:$u';
  if (!u.startsWith('http')) {
    if (base.isEmpty) return '';
    try {
      u = Uri.parse(base).resolve(u).toString();
    } catch (_) {
      return '';
    }
  }
  if (u.startsWith('http://')) u = 'https://${u.substring(7)}';
  return u;
}

({String title, double price, String image})? _findLdProduct(dynamic j) {
  if (j is List) {
    for (final e in j) {
      final r = _findLdProduct(e);
      if (r != null) return r;
    }
    return null;
  }
  if (j is! Map) return null;
  if (j['@graph'] != null) return _findLdProduct(j['@graph']);
  final type = j['@type'];
  final isProduct = type == 'Product' || (type is List && type.contains('Product'));
  if (!isProduct) return null;
  final name = '${j['name'] ?? ''}';
  return (title: name, price: _offerPrice(j['offers']), image: _ldImage(j['image']));
}

String _ldImage(dynamic v) {
  if (v == null) return '';
  if (v is String) return v;
  if (v is List) return v.isEmpty ? '' : _ldImage(v.first);
  if (v is Map) return '${v['url'] ?? v['contentUrl'] ?? ''}';
  return '';
}

double _offerPrice(dynamic o) {
  if (o == null) return 0;
  if (o is List) {
    final ps = o.map(_offerPrice).where((p) => p > 0).toList()..sort();
    return ps.isEmpty ? 0 : ps.first;
  }
  if (o is Map) {
    for (final k in ['price', 'lowPrice', 'highPrice']) {
      final v = _num(o[k]);
      if (v > 0) return v;
    }
    if (o['priceSpecification'] != null) return _offerPrice(o['priceSpecification']);
    if (o['offers'] != null) return _offerPrice(o['offers']);
  }
  return 0;
}

/// Ответ Kaspi `POST /yml/offer-view/offers/{id}` → самая низкая цена и название.
({String title, double price}) parseKaspiOffers(String body) {
  try {
    final j = jsonDecode(body);
    final offers = (j is Map ? j['offers'] : null);
    if (offers is! List) return (title: '', price: 0);
    var best = 0.0;
    var title = '';
    for (final o in offers) {
      if (o is! Map) continue;
      final p = _num(o['price']);
      if (p > 0 && (best == 0 || p < best)) best = p;
      if (title.isEmpty) title = '${o['title'] ?? o['name'] ?? ''}';
    }
    return (title: _clean(title), price: best);
  } catch (_) {
    return (title: '', price: 0);
  }
}

/// Ищет название, цену и фото в JSON-ответе ИИ: {"title":"...","price":123,"image":"https://..."}.
({String title, double price, String image})? parseAiPriceJson(String text) {
  final cleaned = text.replaceAll(RegExp(r'```(json)?'), '');
  for (final m in RegExp(r'\{[^{}]*\}').allMatches(cleaned)) {
    try {
      final j = jsonDecode(m.group(0)!) as Map<String, dynamic>;
      if (!j.containsKey('price') && !j.containsKey('title')) continue;
      final img = absoluteImageUrl('${j['image'] ?? ''}');
      return (
        title: _clean('${j['title'] ?? ''}'),
        price: _num(j['price']),
        image: RegExp(r'^https://[^\s]+$').hasMatch(img) ? img : '',
      );
    } catch (_) {}
  }
  return null;
}

String? _meta(String html, String prop) {
  final p = RegExp.escape(prop);
  return RegExp('<meta[^>]+(?:property|name)=["\']$p["\'][^>]*content=["\']([^"\']*)', caseSensitive: false)
          .firstMatch(html)
          ?.group(1) ??
      RegExp('<meta[^>]+content=["\']([^"\']*)["\'][^>]*(?:property|name)=["\']$p["\']', caseSensitive: false)
          .firstMatch(html)
          ?.group(1);
}

String? _tag(String html, String tag) =>
    RegExp('<$tag[^>]*>([^<]*)</$tag>', caseSensitive: false).firstMatch(html)?.group(1);

double _num(dynamic v) {
  if (v == null) return 0;
  if (v is num) return v.toDouble();
  var s = '$v'.replaceAll(RegExp(r'[\s  ₸]|тг|KZT', caseSensitive: false), '');
  // «189 990,00» → 189990.00 ; «189,990» → 189990
  if (RegExp(r',\d{1,2}$').hasMatch(s)) {
    s = s.replaceAll('.', '').replaceAll(',', '.');
  } else {
    s = s.replaceAll(',', '');
  }
  s = s.replaceAll(RegExp(r'[^\d.]'), '');
  return double.tryParse(s) ?? 0;
}

String _clean(String s) => cleanProductTitle(s);

// ---------------- Очистка названия ----------------

const _namedEntities = <String, String>{
  'amp': '&', 'quot': '"', 'apos': "'", 'lt': '<', 'gt': '>', 'nbsp': ' ', 'ensp': ' ', 'emsp': ' ',
  'thinsp': ' ', 'ndash': '–', 'mdash': '—', 'minus': '−', 'laquo': '«', 'raquo': '»', 'lsquo': '‘',
  'rsquo': '’', 'sbquo': '‚', 'ldquo': '“', 'rdquo': '”', 'bdquo': '„', 'hellip': '…', 'copy': '©',
  'reg': '®', 'trade': '™', 'times': '×', 'deg': '°', 'plusmn': '±', 'middot': '·', 'bull': '•',
  'shy': '', 'zwj': '', 'zwnj': '', 'lrm': '', 'rlm': '', 'frac12': '½', 'euro': '€', 'pound': '£',
  'yen': '¥', 'cent': '¢', 'sect': '§', 'para': '¶', 'micro': 'µ', 'prime': '′', 'Prime': '″',
};

final _entityRe = RegExp(r'&(#[xX][0-9a-fA-F]{1,6}|#\d{1,7}|[a-zA-Z][a-zA-Z0-9]{1,8});?');

/// «&#x41A;&#x443;&#x43F;&#x438;&#x442;&#x44C;» → «Купить». Понимает &#x..; (hex), &#..; (десятичные)
/// и именованные (&amp; &laquo; &ndash; …), в том числе дважды закодированные («&amp;#x41A;»).
String decodeHtmlEntities(String s) {
  if (!s.contains('&')) return s;
  for (var pass = 0; pass < 3 && s.contains('&'); pass++) {
    final before = s;
    s = s.replaceAllMapped(_entityRe, (m) {
      final e = m.group(1)!;
      if (e.startsWith('#')) {
        final hex = e.length > 1 && (e[1] == 'x' || e[1] == 'X');
        final code = int.tryParse(hex ? e.substring(2) : e.substring(1), radix: hex ? 16 : 10);
        if (code == null || code <= 0 || code > 0x10FFFF || (code >= 0xD800 && code <= 0xDFFF)) return m.group(0)!;
        return String.fromCharCode(code);
      }
      final named = _namedEntities[e] ?? _namedEntities[e.toLowerCase()];
      return named ?? m.group(0)!;
    });
    if (s == before) break;
  }
  return s;
}

/// Слова магазинов и рекламы — если кусок заголовка состоит из них, это не название товара.
final _boilerSegment = RegExp(
    r'(магазин|маркетплейс|marketplace|online store|интернет|kaspi|technodom|sulpak|mechta|alser|wildberries|'
    r'ozon|amazon|halyk|forte|evrika|shop\.kz|flip\.kz|marwin|lamoda|aliexpress|официальн|доставк|отзыв|'
    r'характеристик|цен[аы]|рассрочк|кредит|скидк|акци|каталог|\.kz\b|\.ru\b|\.com\b|сатып|дүкен)',
    caseSensitive: false);

/// Сразу после названия товара магазины пишут «купить», «цена», «отзывы»… — отрезаем от этого места.
final _boilerTail = RegExp(
    r'[\s,]+(?:купить|покупайте|заказать|сатып\s+ал\S*|buy|по\s+(?:низкой\s+|выгодной\s+|лучшей\s+)?цен\S*|'
    r'цена|цены|стоимость|отзывы|характеристики|в\s+интернет[\s-]магазине|в\s+магазине|'
    r'интернет[\s-]магазин|с\s+доставкой|в\s+рассрочку|в\s+кредит|на\s+(?:kaspi|ozon|wildberries|'
    r'technodom|sulpak|mechta|alser|halyk|forte|amazon)\S*|бағасы|арзан)(?=[\s,.:;!|–—-]|$)[\s\S]*$',
    caseSensitive: false);

/// «… в Алматы», «… в Алматы, Астане», «… в городе Шымкент», «… в Казахстане».
final _cityTail = RegExp(
    r'\s+(?:в|во)\s+(?:г\.\s*|городе\s+)?(?:алматы|астан[аеуы]|нур-султан[ае]?|шымкент[ае]?|караганд[аеуы]|'
    r'актобе|тараз[ае]?|павлодар[ае]?|усть-каменогорск[ае]?|семе[йе]|атырау|костана[йе]|кызылорд[аеуы]|уральск[ае]?|'
    r'петропавловск[ае]?|актау|темиртау|туркестан[ае]?|кокшетау|талдыкорган[ае]?|экибастуз[ае]?|рудном|жезказган[ае]?|'
    r'казахстан[ае]?|рк|россии|москв[аеу]|санкт-петербург[ае]?|минск[ае]?|ташкент[ае]?|бишкек[ае]?)'
    r'(?:\s*(?:,|и)\s*[а-яё-]+)*\s*$',
    caseSensitive: false);

/// Приводит заголовок страницы магазина к названию товара:
/// «Купить Шлепанцы adidas синий в Алматы – Магазин на Kaspi.kz» → «Шлепанцы adidas синий».
/// Работает и для названий из JSON-LD, ответа Kaspi, ИИ и текста «Поделиться».
String cleanProductTitle(String raw) {
  var s = decodeHtmlEntities(raw)
      .replaceAll(RegExp(r'<[^>]*>'), ' ')
      .replaceAll(RegExp(r'[\s\u00a0\u200b]+'), ' ')
      .trim();
  if (s.isEmpty) return '';
  final decoded = s;

  // Amazon: «Amazon.com: Apple AirPods Pro 2 : Electronics»
  final amazon = RegExp(r'^amazon\.[a-z.]+\s*:\s*(.+?)(?:\s+:\s+[^:]{2,40})?$', caseSensitive: false).firstMatch(s);
  if (amazon != null) s = amazon.group(1)!;

  // Делим по разделителям « | », « – », « — », « - », «::» и берём первый кусок, который не про магазин.
  final parts = s.split(RegExp(r'\s+[|–—]\s*|\s*[|–—]\s+|\s\|\s?|\s+-\s+|\s*::\s*'))
      .map((p) => p.trim())
      .where((p) => p.isNotEmpty)
      .toList();
  String pick = parts.isEmpty ? s : parts.first;
  for (final p in parts) {
    final t = _stripBoiler(p);
    if (t.length >= 2 && !_isBoilerOnly(p, t)) {
      pick = p;
      break;
    }
  }
  var out = _stripBoiler(pick);

  if (out.length < 2) {
    // Ничего толкового не осталось — отдаём хотя бы раскодированный текст без «Купить».
    out = decoded.replaceFirst(RegExp(r'^(?:купить|сатып\s+алу|buy)\s+', caseSensitive: false), '').trim();
  }
  if (out.isNotEmpty) out = out[0].toUpperCase() + out.substring(1);
  return out;
}

bool _isBoilerOnly(String part, String stripped) {
  // «Магазин на Kaspi.kz», «Интернет-магазин Sulpak», «Kaspi.kz» — кусок про магазин.
  if (!_boilerSegment.hasMatch(part)) return false;
  final words = stripped.split(' ').where((w) => w.isNotEmpty).toList();
  final shopWords = words.where((w) => _boilerSegment.hasMatch(w) || RegExp(r'^(на|в|и|от|с|the|of|official)$', caseSensitive: false).hasMatch(w));
  return shopWords.length == words.length || stripped.length < 3;
}

String _stripBoiler(String s) {
  var t = s.trim();
  for (var i = 0; i < 3; i++) {
    final before = t;
    t = t
        .replaceFirst(RegExp(r'^(?:купить|покупайте|заказать|сатып\s+алу|buy|цена\s+на|отзывы\s+о)\s+', caseSensitive: false), '')
        .replaceFirst(_boilerTail, '')
        .replaceFirst(_cityTail, '')
        .replaceFirst(RegExp(r'\s*\((?:арт\.?\s*)?\d{4,}\)\s*$'), '') // Ozon: «… (123456789)»
        .replaceFirst(RegExp(r'\s*(?:арт(?:икул)?\.?|код\s+товара|sku)\s*:?\s*\d{4,}\s*$', caseSensitive: false), '')
        .replaceFirst(RegExp(r'^[\s:,.;!|–—-]+|[\s:,.;!|–—-]+$'), '')
        .trim();
    if (t == before) break;
  }
  return t;
}
