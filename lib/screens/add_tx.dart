import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../data/repo.dart';
import '../models.dart';
import '../services/categorizer.dart';
import '../services/insights.dart';
import '../state.dart';
import '../theme.dart';
import '../widgets/common.dart';

class AddTxScreen extends StatefulWidget {
  const AddTxScreen({super.key});
  @override
  State<AddTxScreen> createState() => _AddTxScreenState();
}

class _AddTxScreenState extends State<AddTxScreen> {
  bool income = false;
  final amount = TextEditingController();
  final title = TextEditingController();
  final note = TextEditingController();
  String? cat;
  bool userPicked = false;
  bool autoPicked = false;
  DateTime date = DateTime.now();
  String account = 'card';
  bool saving = false;

  double get value => parseAmount(amount.text) ?? 0;

  void _onTitle(String v) {
    if (userPicked || income) return;
    final c = categorizeByRules(v);
    setState(() {
      cat = c;
      autoPicked = c != null;
    });
  }

  Future<void> _save(AppState s) async {
    if (value <= 0 || saving) return;
    setState(() => saving = true);
    final messenger = ScaffoldMessenger.maybeOf(context);
    // Сначала сохраняем сразу (категория по правилам или «другое»),
    // а ИИ уточняет категорию уже в фоне. Так запись не теряется,
    // даже если ИИ долго отвечает или недоступен.
    final needAi = cat == null && !income;
    final tx = Tx(
      id: Repo.newId(),
      amount: value,
      income: income,
      category: cat ?? (income ? await s.ai.categorize(title.text, income: true) : 'other'),
      title: title.text.trim(),
      note: note.text.trim(),
      date: date,
      account: account,
    );
    try {
      await s.addTx(tx).timeout(const Duration(seconds: 15));
    } catch (e) {
      if (mounted) setState(() => saving = false);
      messenger?.showSnackBar(SnackBar(content: Text('${s.t('save_failed')} ($e)')));
      return;
    }
    if (needAi && title.text.trim().isNotEmpty) {
      s.ai.categorize(tx.title).then((c) {
        if (c == 'other') return;
        s.addTx(Tx(
          id: tx.id,
          amount: tx.amount,
          income: tx.income,
          category: c,
          title: tx.title,
          note: tx.note,
          date: tx.date,
          account: tx.account,
        )).catchError((_) {});
      });
    }
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final t = s.t;
    final cats = income ? incomeCats : expenseCats;
    final isToday = Stats.sameDay(date, DateTime.now());
    final after = s.stats.limitLeft - (income || !isToday ? 0 : value);
    final months = t('months_gen').split(',');
    return Scaffold(
      appBar: AppBar(
        title: Text(t('new_tx'), style: const TextStyle(fontWeight: FontWeight.w800)),
        centerTitle: true,
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
        children: [
          Segmented(
            labels: [t('expense'), t('income')],
            value: income ? 1 : 0,
            activeText: income ? kGreen : kRed,
            onChanged: (v) => setState(() {
              income = v == 1;
              cat = null;
              userPicked = false;
              autoPicked = false;
              if (!income) _onTitle(title.text);
            }),
          ),
          const SizedBox(height: 12),
          QCard(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
            child: Column(children: [
              Text(t('amount'), style: TextStyle(color: context.q.muted)),
              TextField(
                controller: amount,
                autofocus: true,
                textAlign: TextAlign.center,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                onChanged: (_) => setState(() {}),
                style: const TextStyle(fontSize: 38, fontWeight: FontWeight.w800),
                decoration: const InputDecoration(
                  hintText: '0',
                  suffixText: '₸',
                  filled: false,
                  border: InputBorder.none,
                  enabledBorder: InputBorder.none,
                  focusedBorder: InputBorder.none,
                ),
              ),
              if (!income && isToday)
                Text('${t('after_purchase')} ${money(after)}',
                    style: TextStyle(color: after < 0 ? kRed : context.q.muted, fontSize: 12.5)),
            ]),
          ),
          const SizedBox(height: 12),
          Label(t('merchant')),
          TextField(
            controller: title,
            onChanged: _onTitle,
            decoration: InputDecoration(hintText: income ? 'Стипендия' : 'Magnum, Coffee Boom, Yandex Go…'),
          ),
          SectionTitle(t('category')),
          GridView.count(
            crossAxisCount: 4,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: 8,
            crossAxisSpacing: 8,
            childAspectRatio: .95,
            children: [
              for (final c in cats)
                Material(
                  color: cat == c.key ? context.cs.primary.withValues(alpha: .12) : context.q.card,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                    side: BorderSide(color: cat == c.key ? context.cs.primary : Colors.transparent, width: 1.5),
                  ),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(16),
                    onTap: () => setState(() {
                      cat = c.key;
                      userPicked = true;
                      autoPicked = false;
                    }),
                    child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                      Icon(c.icon, color: cat == c.key ? context.cs.primary : null),
                      const SizedBox(height: 6),
                      Text(t('cat_${c.key}'),
                          textAlign: TextAlign.center,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: 11.5, color: cat == c.key ? context.cs.primary : null)),
                    ]),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 14),
          QCard(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
            child: Column(children: [
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(t('date'), style: TextStyle(color: context.q.muted)),
                trailing: Text(
                  isToday ? '${t('today')}, ${date.day} ${months[date.month - 1]}' : '${date.day} ${months[date.month - 1]} ${date.year}',
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                onTap: () async {
                  final d = await showDatePicker(
                    context: context,
                    initialDate: date,
                    firstDate: DateTime(2020),
                    lastDate: DateTime.now().add(const Duration(days: 365)),
                  );
                  if (d != null) {
                    final n = DateTime.now();
                    setState(() => date = DateTime(d.year, d.month, d.day, n.hour, n.minute));
                  }
                },
              ),
              const Divider(height: 1),
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(t('account'), style: TextStyle(color: context.q.muted)),
                trailing: Text(t(account), style: const TextStyle(fontWeight: FontWeight.w700)),
                onTap: () => setState(() => account = account == 'card' ? 'cash' : 'card'),
              ),
              const Divider(height: 1),
              TextField(
                controller: note,
                decoration: InputDecoration(
                  hintText: t('comment'),
                  filled: false,
                  border: InputBorder.none,
                  enabledBorder: InputBorder.none,
                  focusedBorder: InputBorder.none,
                  contentPadding: const EdgeInsets.symmetric(vertical: 16),
                ),
              ),
            ]),
          ),
          if (autoPicked && cat != null) ...[
            const SizedBox(height: 12),
            QCard(
              color: context.q.tipBg,
              padding: const EdgeInsets.all(12),
              child: Row(children: [
                const Icon(Icons.auto_awesome, color: kAmber, size: 18),
                const SizedBox(width: 10),
                Expanded(child: Text(t('ai_categorized'), style: const TextStyle(fontSize: 12.5))),
              ]),
            ),
          ],
          const SizedBox(height: 18),
          FilledButton(
            onPressed: value <= 0 || saving ? null : () => _save(s),
            child: saving
                ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.4, color: Colors.white))
                : Text(t('save')),
          ),
        ],
      ),
    );
  }
}

