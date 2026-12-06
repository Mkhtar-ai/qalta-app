/// Разбор текста уведомления банка (Kaspi) в трату или поступление.
///
/// Правила простые и прозрачные: сумму считает код, а не ИИ.
/// Если формат незнакомый, возвращаем null — тогда можно спросить ИИ.
class BankPush {
  final double amount;
  final String merchant;
  final bool income;
  const BankPush(this.amount, this.merchant, {this.income = false});
  @override
  String toString() => '${income ? '+' : '-'}$amount $merchant';
}

// Сумма с валютой: «1 500 ₸», «12 345,50 ₸», «-2000 тг», «KZT 990», «₸1 500».
final _num = r'(\d{1,3}(?:[   ]\d{3})+|\d+)(?:[.,](\d{1,2}))?';
final _amountAfter = RegExp('[-−–]?\\s?$_num\\s*(?:₸|тг\\.?(?![а-яё])|тенге|теңге|kzt)', caseSensitive: false);
final _amountBefore = RegExp('(?:₸|kzt)\\s?$_num', caseSensitive: false);

const _balanceWords = ['баланс', 'остаток', 'доступно', 'қалдық', 'қолжетімді', 'balance', 'available', 'лимит'];
const _incomeWords = [
  'пополнен', 'поступлен', 'зачислен', 'вам перевел', 'вам отправил', 'перевод от', 'возврат',
  'кешбэк', 'cashback', 'түсті', 'түсім', 'толықтыр', 'сізге аудар', 'қайтарым', 'received', 'refund',
];
const _expenseWords = [
  'покупка', 'оплата', 'платеж', 'платёж', 'списан', 'снятие', 'перевод', 'kaspi qr', 'qr',
  'сатып алу', 'төлем', 'аударым', 'шешу', 'purchase', 'payment', 'paid',
];
// Это не трата: коды, реклама, отказы.
const _skipWords = [
  'код подтверждения', 'код для', 'растау коды', 'отклон', 'недостаточно', 'не прошла', 'отменен', 'отменён',
  'одобрен кредит', 'вам одобрен', 'рассрочк', 'акция', 'скидк', 'жеңілдік',
];

double _value(RegExpMatch m) {
  final whole = m.group(1)!.replaceAll(RegExp(r'[   ]'), '');
  final frac = m.group(2);
  return double.parse(frac == null ? whole : '$whole.$frac');
}

/// Первая сумма, которая не баланс («Доступно 12 000 ₸» пропускаем).
(double, int, int)? _findAmount(String text) {
  final all = [..._amountAfter.allMatches(text), ..._amountBefore.allMatches(text)]
    ..sort((a, b) => a.start.compareTo(b.start));
  var prevEnd = 0;
  for (final m in all) {
    if (m.start < prevEnd) continue;
    var seg = text.substring(prevEnd, m.start);
    seg = seg.split(RegExp(r'[.;\n]')).last.toLowerCase();
    prevEnd = m.end;
    if (_balanceWords.any(seg.contains)) continue;
    final v = _value(m);
    if (v > 0) return (v, m.start, m.end);
  }
  return null;
}

String _merchant(String text) {
  var s = text;
  // Убираем фразы с балансом целиком: «Доступно 12 000 ₸».
  s = s.replaceAll(
      RegExp('(${_balanceWords.join('|')})[^.;\\n]*', caseSensitive: false), ' ');
  s = s.replaceAll(_amountAfter, ' ').replaceAll(_amountBefore, ' ');
  s = s.replaceAll(RegExp(r'\*+\s?\d{2,4}'), ' '); // маска карты *1234
  s = s.replaceAll(
      RegExp(
          r'(kaspi\.kz|kaspi gold|kaspi red|kaspi qr|kaspi pay|kaspi|покупка|оплата|перевод|аударым|платёж|платеж|списание|списано|успешно|сатып алу|төлем|с карты|картой|по карте|карта|в магазине|purchase|payment|paid)',
          caseSensitive: false),
      ' ');
  s = s.replaceAll(RegExp(r'(^|\s)(в|на|у|из|с|со|at|in|to)(?=\s|$)', caseSensitive: false), ' ');
  s = s.replaceAll(RegExp(r'\d{1,2}[.:]\d{2}([.:]\d{2,4})?'), ' '); // время/дата
  s = s.replaceAll(RegExp(r'(^|\s)[.,:;!\-–—]+(?=\s|$)'), ' ');
  s = s.replaceAll(RegExp(r'(^|\s)[.,:;!\-–—]+(?=\s|$)'), ' ');
  s = s.replaceAll(RegExp(r'\s+'), ' ').trim();
  s = s.replaceAll(RegExp(r'^[\s.,:;!\-–—]+|[\s.,:;!\-–—]+$'), '');
  if (s.length > 40) s = s.substring(0, 40).trim();
  return s;
}

/// [title] и [text] — заголовок и текст уведомления.
BankPush? parseBankPush(String title, String text) {
  final full = [title.trim(), text.trim()].where((e) => e.isNotEmpty).join('. ');
  final low = full.toLowerCase();
  if (_skipWords.any(low.contains)) return null;
  final found = _findAmount(full);
  if (found == null) return null;
  final income = _incomeWords.any(low.contains);
  final expense = _expenseWords.any(low.contains);
  if (!income && !expense) return null;
  // Магазин ищем в тексте (заголовок обычно «Kaspi.kz» или «Покупка»).
  var merchant = _merchant(text);
  if (merchant.isEmpty) merchant = _merchant(title);
  if (income) {
    merchant = merchant.replaceAll(
        RegExp(r'(^от\s|пополнение|поступление|зачисление|перевод от|вам перевели|возврат|түсті|from)', caseSensitive: false),
        ' ').replaceAll(RegExp(r'\s+'), ' ').trim();
  }
  if (merchant.isEmpty) merchant = 'Kaspi';
  return BankPush(found.$1, merchant, income: income);
}

/// Есть ли в тексте сумма в тенге (тогда незнакомый формат можно отдать ИИ).
bool hasTengeAmount(String s) => _findAmount(s) != null;
