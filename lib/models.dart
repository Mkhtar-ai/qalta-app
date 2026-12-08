import 'package:material_ui/material_ui.dart';

/// Категории расходов и доходов. Ключ хранится в базе, подпись — в l10n.
class Cat {
  final String key;
  final IconData icon;
  final Color color;
  final bool income;
  const Cat(this.key, this.icon, this.color, {this.income = false});
}

const expenseCats = <Cat>[
  Cat('food', Icons.shopping_cart_outlined, Color(0xFF0B5D50)),
  Cat('cafe', Icons.local_cafe_outlined, Color(0xFFE8962E)),
  Cat('transport', Icons.directions_bus_outlined, Color(0xFF2F6FD6)),
  Cat('fun', Icons.sports_esports_outlined, Color(0xFF8E5BD8)),
  Cat('clothes', Icons.checkroom_outlined, Color(0xFFD65A8A)),
  Cat('phone', Icons.smartphone_outlined, Color(0xFF3AA6B9)),
  Cat('health', Icons.favorite_border, Color(0xFFD64545)),
  Cat('home', Icons.home_outlined, Color(0xFF6B8F2A)),
  Cat('study', Icons.school_outlined, Color(0xFF4A5BC4)),
  Cat('other', Icons.more_horiz, Color(0xFF9AA5A1)),
];

const incomeCats = <Cat>[
  Cat('stipend', Icons.school_outlined, Color(0xFF0B5D50), income: true),
  Cat('salary', Icons.work_outline, Color(0xFF2F6FD6), income: true),
  Cat('transfer', Icons.swap_horiz, Color(0xFFE8962E), income: true),
  Cat('other_income', Icons.add_circle_outline, Color(0xFF9AA5A1), income: true),
];

Cat catOf(String key) => [...expenseCats, ...incomeCats]
    .firstWhere((c) => c.key == key, orElse: () => expenseCats.last);

class Tx {
  final String id;
  final double amount; // всегда положительная
  final bool income;
  final String category;
  final String title; // магазин / название
  final String note;
  final DateTime date;
  final String account; // card | cash
  final String source; // manual | applepay | kaspi

  Tx({
    required this.id,
    required this.amount,
    required this.income,
    required this.category,
    required this.title,
    this.note = '',
    required this.date,
    this.account = 'card',
    this.source = 'manual',
  });

  double get signed => income ? amount : -amount;

  Map<String, dynamic> toMap() => {
        'amount': amount,
        'income': income,
        'category': category,
        'title': title,
        'note': note,
        'date': date.millisecondsSinceEpoch,
        'account': account,
        'source': source,
      };

  factory Tx.fromMap(String id, Map<String, dynamic> m) => Tx(
        id: id,
        amount: (m['amount'] as num?)?.toDouble() ?? 0,
        income: m['income'] == true,
        category: m['category'] as String? ?? 'other',
        title: m['title'] as String? ?? '',
        note: m['note'] as String? ?? '',
        date: DateTime.fromMillisecondsSinceEpoch(
            (m['date'] as num?)?.toInt() ?? 0),
        account: m['account'] as String? ?? 'card',
        source: m['source'] as String? ?? 'manual',
      );
}

class Goal {
  final String id;
  final String title;
  final String url;
  final double price;
  final double saved;
  final DateTime deadline;
  final bool must; // обязательная или «если останутся деньги»
  final String icon; // headphones | laptop | phone | travel | gift | other
  final DateTime? priceUpdated;
  /// Фото товара: ссылка с сайта магазина или своё фото (data:image/jpeg;base64,…).
  final String image;

  Goal({
    required this.id,
    required this.title,
    this.url = '',
    required this.price,
    this.saved = 0,
    required this.deadline,
    this.must = true,
    this.icon = 'other',
    this.priceUpdated,
    this.image = '',
  });

  double get progress => price <= 0 ? 0 : (saved / price).clamp(0, 1);
  double get left => (price - saved).clamp(0, double.infinity);

  int get monthsLeft {
    final now = DateTime.now();
    final m = (deadline.year - now.year) * 12 + deadline.month - now.month;
    return m < 1 ? 1 : m;
  }

  int get daysLeft {
    final d = deadline.difference(DateTime.now()).inDays;
    return d < 1 ? 1 : d;
  }

  double get perMonth => left / monthsLeft;
  double get perDay => left / daysLeft;

  Goal copyWith({
    String? title,
    String? url,
    double? price,
    double? saved,
    DateTime? deadline,
    bool? must,
    String? icon,
    DateTime? priceUpdated,
    String? image,
  }) =>
      Goal(
        id: id,
        title: title ?? this.title,
        url: url ?? this.url,
        price: price ?? this.price,
        saved: saved ?? this.saved,
        deadline: deadline ?? this.deadline,
        must: must ?? this.must,
        icon: icon ?? this.icon,
        priceUpdated: priceUpdated ?? this.priceUpdated,
        image: image ?? this.image,
      );

  Map<String, dynamic> toMap() => {
        'title': title,
        'url': url,
        'price': price,
        'saved': saved,
        'deadline': deadline.millisecondsSinceEpoch,
        'must': must,
        'icon': icon,
        'priceUpdated': priceUpdated?.millisecondsSinceEpoch,
        'image': image,
      };

  factory Goal.fromMap(String id, Map<String, dynamic> m) => Goal(
        id: id,
        title: m['title'] as String? ?? '',
        url: m['url'] as String? ?? '',
        price: (m['price'] as num?)?.toDouble() ?? 0,
        saved: (m['saved'] as num?)?.toDouble() ?? 0,
        deadline: DateTime.fromMillisecondsSinceEpoch(
            (m['deadline'] as num?)?.toInt() ?? 0),
        must: m['must'] != false,
        icon: m['icon'] as String? ?? 'other',
        priceUpdated: m['priceUpdated'] == null
            ? null
            : DateTime.fromMillisecondsSinceEpoch(
                (m['priceUpdated'] as num).toInt()),
        image: m['image'] as String? ?? '',
      );
}

const goalIcons = <String, IconData>{
  'headphones': Icons.headphones_outlined,
  'laptop': Icons.laptop_mac_outlined,
  'phone': Icons.smartphone_outlined,
  'travel': Icons.flight_takeoff_outlined,
  'gift': Icons.card_giftcard_outlined,
  'other': Icons.flag_outlined,
};

class Profile {
  final String name;
  final double startBalance;
  final double dailyLimit;
  final int payday; // день месяца стипендии/зарплаты
  final String lang; // kk | ru | en
  final String theme; // system | light | dark
  final int streak;
  final String lastLesson; // yyyy-mm-dd
  final int lessonIndex;

  const Profile({
    this.name = '',
    this.startBalance = 0,
    this.dailyLimit = 6000,
    this.payday = 15,
    this.lang = 'ru',
    this.theme = 'system',
    this.streak = 0,
    this.lastLesson = '',
    this.lessonIndex = 0,
  });

  Profile copyWith({
    String? name,
    double? startBalance,
    double? dailyLimit,
    int? payday,
    String? lang,
    String? theme,
    int? streak,
    String? lastLesson,
    int? lessonIndex,
  }) =>
      Profile(
        name: name ?? this.name,
        startBalance: startBalance ?? this.startBalance,
        dailyLimit: dailyLimit ?? this.dailyLimit,
        payday: payday ?? this.payday,
        lang: lang ?? this.lang,
        theme: theme ?? this.theme,
        streak: streak ?? this.streak,
        lastLesson: lastLesson ?? this.lastLesson,
        lessonIndex: lessonIndex ?? this.lessonIndex,
      );

  Map<String, dynamic> toMap() => {
        'name': name,
        'startBalance': startBalance,
        'dailyLimit': dailyLimit,
        'payday': payday,
        'lang': lang,
        'theme': theme,
        'streak': streak,
        'lastLesson': lastLesson,
        'lessonIndex': lessonIndex,
      };

  factory Profile.fromMap(Map<String, dynamic>? m) {
    m ??= {};
    return Profile(
      name: m['name'] as String? ?? '',
      startBalance: (m['startBalance'] as num?)?.toDouble() ?? 0,
      dailyLimit: (m['dailyLimit'] as num?)?.toDouble() ?? 6000,
      payday: (m['payday'] as num?)?.toInt() ?? 15,
      lang: m['lang'] as String? ?? 'ru',
      theme: m['theme'] as String? ?? 'system',
      streak: (m['streak'] as num?)?.toInt() ?? 0,
      lastLesson: m['lastLesson'] as String? ?? '',
      lessonIndex: (m['lessonIndex'] as num?)?.toInt() ?? 0,
    );
  }
}

class ChatMsg {
  final bool fromUser;
  final String text;
  ChatMsg(this.fromUser, this.text);
  Map<String, dynamic> toMap() => {'u': fromUser, 't': text};
  factory ChatMsg.fromMap(Map<String, dynamic> m) =>
      ChatMsg(m['u'] == true, m['t'] as String? ?? '');
}
