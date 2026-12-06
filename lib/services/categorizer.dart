// Автоматическое определение категории по названию магазина.
// Сначала — словарь популярных мест Казахстана; если не нашли — спрашиваем ИИ.

const _rules = <String, List<String>>{
  'food': [
    'magnum', 'small', 'smal', 'galmart', 'анвар', 'anvar', 'ramstore', 'metro cash', 'arbuz',
    'airba fresh', 'airbafresh', 'toimart', 'дәмді', 'супермаркет', 'market', 'маркет', 'продукт',
    'grocery', 'kaspi магазин', 'carrefour', 'interfood', 'gross', 'минимаркет',
  ],
  'cafe': [
    'coffee', 'кофе', 'cafe', 'кафе', 'starbucks', 'kfc', 'mcdonald', 'burger', 'бургер', 'doner',
    'донер', 'pizza', 'пицц', 'dodo', 'додо', 'restaurant', 'ресторан', 'salam bro', 'hardee',
    'wolt', 'glovo', 'chocofood', 'яндекс еда', 'yandex eats', 'столовая', 'canteen', 'bistro',
    'шаурма', 'bubble tea', 'lanchi', 'дастархан',
  ],
  'transport': [
    'taxi', 'такси', 'yandex go', 'яндекс go', 'uber', 'indrive', 'onay', 'онай', 'avtobus',
    'автобус', 'metro almaty', 'helios', 'гелиос', 'qazaq oil', 'sinooil', 'kmg', 'азс', 'fuel',
    'parking', 'парковка', 'air astana', 'scat', 'fly arystan', 'airba', 'бензин',
  ],
  'fun': [
    'kino', 'кино', 'cinema', 'chaplin', 'kinopark', 'steam', 'playstation', 'netflix', 'spotify',
    'youtube', 'ivi', 'кинопоиск', 'game', 'игр', 'боулинг', 'bowling', 'концерт', 'ticketon',
    'kassir', 'club', 'клуб', 'apple.com/bill', 'apple music',
  ],
  'clothes': [
    'zara', 'h&m', 'lc waikiki', 'lcw', 'bershka', 'pull&bear', 'stradivarius', 'adidas', 'nike',
    'puma', 'defacto', 'colin', 'одежд', 'обув', 'shoes', 'wildberries', 'lamoda', 'mango',
    'koton', 'reserved', 'uniqlo',
  ],
  'phone': [
    'beeline', 'билайн', 'kcell', 'activ', 'актив', 'tele2', 'теле2', 'altel', 'алтел',
    'kazakhtelecom', 'казахтелеком', 'internet', 'интернет', 'icloud', 'google storage',
  ],
  'health': [
    'аптек', 'apteka', 'pharm', 'europharma', 'биосфера', 'sadyhan', 'садыхан', 'клиник', 'clinic',
    'invitro', 'инвитро', 'олимп', 'стоматолог', 'dental', 'fitness', 'фитнес', 'gym',
  ],
  'home': [
    'аренд', 'rental', 'квартир', 'коммунал', 'alseco', 'алсеко', 'электроэнерг', 'газоснаб',
    'водоканал', 'ikea', 'leroy', 'мебель', 'technodom', 'технодом', 'sulpak', 'mechta', 'меломан',
  ],
  'study': [
    'универ', 'university', 'колледж', 'college', 'курс', 'course', 'udemy', 'coursera',
    'книг', 'book', 'канц', 'kaspi обучение', 'skillbox', 'school', 'школ', 'стипенд',
  ],
};

String? categorizeByRules(String title) {
  final s = title.toLowerCase();
  if (s.trim().isEmpty) return null;
  for (final e in _rules.entries) {
    for (final w in e.value) {
      if (s.contains(w)) return e.key;
    }
  }
  return null;
}

/// Сумму из «Команд» iPhone можно получить в разном виде:
/// «8 450,00 ₸», «₸8,450.00», «8450», «KZT 8 450». Приводим к числу.
double? parseAmount(String raw) {
  var s = raw.replaceAll(RegExp(r'[^0-9,.\-]'), '');
  s = s.replaceAll('-', '');
  if (s.isEmpty) return null;
  final lastSep = s.lastIndexOf(RegExp(r'[,.]'));
  if (lastSep >= 0) {
    final after = s.substring(lastSep + 1);
    final before = s.substring(0, lastSep).replaceAll(RegExp(r'[,.]'), '');
    if (after.length <= 2) {
      s = '$before.$after';
    } else {
      s = before + after;
    }
  }
  return double.tryParse(s);
}
