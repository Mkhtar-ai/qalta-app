import '../l10n.dart';
import '../models.dart';
import '../theme.dart';

/// Подсчёты по операциям: суммы, сравнения, прогнозы.
/// Работает без интернета и без ИИ — это основа для советов и для контекста ИИ-чата.
class Stats {
  final List<Tx> txs;
  final Profile p;
  final List<Goal> goals;
  final DateTime now;
  Stats(this.txs, this.p, this.goals, {DateTime? now}) : now = now ?? DateTime.now();

  static bool sameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  double get balance => p.startBalance + txs.fold<double>(0, (s, t) => s + t.signed);

  Iterable<Tx> inMonth(int year, int month) =>
      txs.where((t) => t.date.year == year && t.date.month == month);

  Iterable<Tx> get thisMonth => inMonth(now.year, now.month);
  Iterable<Tx> get lastMonth {
    final d = DateTime(now.year, now.month - 1);
    return inMonth(d.year, d.month);
  }

  static double sumExp(Iterable<Tx> l) => l.where((t) => !t.income).fold(0, (s, t) => s + t.amount);
  static double sumInc(Iterable<Tx> l) => l.where((t) => t.income).fold(0, (s, t) => s + t.amount);

  double get monthIncome => sumInc(thisMonth);
  double get monthExpense => sumExp(thisMonth);

  double get spentToday => sumExp(txs.where((t) => sameDay(t.date, now)));
  double get limitLeft => p.dailyLimit - spentToday;

  DateTime get nextPayday {
    var d = DateTime(now.year, now.month, p.payday);
    if (!d.isAfter(DateTime(now.year, now.month, now.day))) {
      d = DateTime(now.year, now.month + 1, p.payday);
    }
    return d;
  }

  int get daysToPayday {
    final d = nextPayday.difference(DateTime(now.year, now.month, now.day)).inDays;
    return d < 1 ? 1 : d;
  }

  double get canSpendPerDay {
    final b = balance;
    return b <= 0 ? 0 : b / daysToPayday;
  }

  static Map<String, double> byCat(Iterable<Tx> l) {
    final m = <String, double>{};
    for (final t in l.where((t) => !t.income)) {
      m[t.category] = (m[t.category] ?? 0) + t.amount;
    }
    final e = m.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
    return Map.fromEntries(e);
  }

  /// Топ магазинов в категории за месяц
  Map<String, double> topMerchants(String cat) {
    final m = <String, double>{};
    for (final t in thisMonth.where((t) => !t.income && t.category == cat)) {
      final k = t.title.isEmpty ? '—' : t.title;
      m[k] = (m[k] ?? 0) + t.amount;
    }
    final e = m.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
    return Map.fromEntries(e.take(3));
  }

  /// Короткий совет на главный экран (без ИИ, по правилам).
  String tip(String lang) {
    final now = byCat(thisMonth);
    final prev = byCat(lastMonth);
    String? bestCat;
    double bestGrowth = 0;
    for (final e in now.entries) {
      final before = prev[e.key] ?? 0;
      if (before > 0 && e.value > before * 1.1 && e.value - before > bestGrowth) {
        bestGrowth = e.value - before;
        bestCat = e.key;
      }
    }
    if (bestCat != null) {
      final pct = ((now[bestCat]! / prev[bestCat]! - 1) * 100).round();
      final c = tr(lang, 'cat_$bestCat');
      final save = money((now[bestCat]! * .3 / 100).round() * 100);
      return switch (lang) {
        'kk' => '«$c» санатына өткен аймен салыстырғанда $pct% көп кетті. Осы шығынды үштен біріне қысқартсаңыз, шамамен $save үнемдейсіз.',
        'en' => 'You spent $pct% more on $c than last month. Cutting it by a third would save about $save.',
        _ => 'На «$c» ушло на $pct% больше, чем в прошлом месяце. Если сократить эту трату на треть, сэкономите около $save.',
      };
    }
    final flexible = now.entries.where((e) => e.key != 'home' && e.key != 'study');
    if (flexible.isNotEmpty) {
      final top = flexible.first;
      final c = tr(lang, 'cat_${top.key}');
      final share = monthExpense == 0 ? 0 : (top.value / monthExpense * 100).round();
      return switch (lang) {
        'kk' => 'Бұл айдағы ең үлкен шығын — «$c» ($share%). Осы санатқа апталық лимит қойып көріңіз.',
        'en' => 'Your biggest spend this month is $c ($share%). Try a weekly cap for this category.',
        _ => 'Больше всего в этом месяце уходит на «$c» ($share%). Попробуйте поставить на эту категорию недельный лимит.',
      };
    }
    return switch (lang) {
      'kk' => 'Бірінші шығындарыңызды қосыңыз — мен оларды талдап, кеңес беремін.',
      'en' => 'Add your first expenses and I will analyse them and give advice.',
      _ => 'Добавьте первые траты — я их проанализирую и подскажу, где можно сэкономить.',
    };
  }

  /// Вывод для экрана аналитики.
  String conclusion(String lang) {
    final early = now.day < 10; // в начале месяца прогноз неточный — смотрим прошлый месяц
    final inc = early ? sumInc(lastMonth) : monthIncome;
    final exp = early ? sumExp(lastMonth) : monthExpense;
    final daysInMonth = DateTime(now.year, now.month + 1, 0).day;
    final projectedExp = early ? exp : exp / now.day * daysInMonth;
    final leftover = inc - projectedExp;
    if (early && (inc > 0 || exp > 0)) {
      final saved = inc - exp;
      return switch (lang) {
        'kk' => saved >= 0
            ? 'Өткен айда ${money(inc)} таптыңыз, ${money(exp)} жұмсадыңыз — ${money(saved)} қалды. Осы айда соның жартысын мақсатқа салып көріңіз.'
            : 'Өткен айда шығын табыстан ${money(-saved)} асты. Осы айда ең үлкен санаттарға лимит қойыңыз.',
        'en' => saved >= 0
            ? 'Last month you earned ${money(inc)} and spent ${money(exp)}, leaving ${money(saved)}. Try putting half of that towards a goal this month.'
            : 'Last month you overspent by ${money(-saved)}. Set limits on your largest categories this month.',
        _ => saved >= 0
            ? 'В прошлом месяце вы заработали ${money(inc)} и потратили ${money(exp)} — осталось ${money(saved)}. В этом месяце попробуйте отложить половину на цель.'
            : 'В прошлом месяце расходы превысили доходы на ${money(-saved)}. В этом месяце поставьте лимит на самые крупные категории.',
      };
    }
    if (inc == 0 && exp == 0) {
      return tr(lang, 'no_data');
    }
    if (leftover >= 0) {
      return switch (lang) {
        'kk' => 'Табысыңыздан аз жұмсайсыз. Осы қарқынмен ай соңында шамамен ${money(leftover)} қалады — оны мақсатқа салыңыз.',
        'en' => 'You spend less than you earn. At this pace you will have about ${money(leftover)} left by month end — put it towards a goal.',
        _ => 'Вы тратите меньше, чем зарабатываете. Если так продолжится, к концу месяца останется около ${money(leftover)} — отложите их на цель.',
      };
    }
    return switch (lang) {
      'kk' => 'Осы қарқынмен ай соңына дейін шығыс табыстан ${money(-leftover)} асады. Ең үлкен санаттарды қысқартыңыз.',
      'en' => 'At this pace you will overspend by ${money(-leftover)} this month. Trim your largest categories.',
      _ => 'Если так продолжится, расходы превысят доходы на ${money(-leftover)} к концу месяца. Сократите самые крупные категории.',
    };
  }

  /// Текстовая сводка данных пользователя для ИИ (контекст).
  String contextForAi() {
    final b = StringBuffer();
    String d(DateTime x) => '${x.year}-${x.month.toString().padLeft(2, '0')}-${x.day.toString().padLeft(2, '0')}';
    b.writeln('Today: ${d(now)}. Currency: KZT (₸).');
    b.writeln('User name: ${p.name}. Balance now: ${balance.round()}.');
    b.writeln('Daily limit: ${p.dailyLimit.round()}, spent today: ${spentToday.round()}.');
    b.writeln('Payday (stipend/salary) on day ${p.payday} of month; days until payday: $daysToPayday; safe to spend per day: ${canSpendPerDay.round()}.');
    b.writeln('This month: income ${monthIncome.round()}, expenses ${monthExpense.round()}.');
    b.writeln('This month by category: ${byCat(thisMonth).map((k, v) => MapEntry(k, v.round()))}.');
    b.writeln('Last month: income ${sumInc(lastMonth).round()}, expenses ${sumExp(lastMonth).round()}, by category: ${byCat(lastMonth).map((k, v) => MapEntry(k, v.round()))}.');
    for (var i = 2; i <= 5; i++) {
      final m = DateTime(now.year, now.month - i);
      final l = inMonth(m.year, m.month);
      b.writeln('${m.year}-${m.month}: income ${sumInc(l).round()}, expenses ${sumExp(l).round()}.');
    }
    if (goals.isNotEmpty) {
      b.writeln('Goals:');
      for (final g in goals) {
        b.writeln('- ${g.title}: price ${g.price.round()}, saved ${g.saved.round()}, deadline ${d(g.deadline)}, ${g.must ? 'must-have' : 'only if money is left'}, needs ${g.perMonth.round()}/month.');
      }
    }
    b.writeln('Last 60 transactions (date | +income/-expense | category | title | note):');
    for (final t in txs.take(60)) {
      b.writeln('${d(t.date)} | ${t.income ? '+' : '-'}${t.amount.round()} | ${t.category} | ${t.title} | ${t.note}');
    }
    return b.toString();
  }
}
