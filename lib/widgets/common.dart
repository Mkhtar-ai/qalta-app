import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../models.dart';
import '../state.dart';
import '../theme.dart';

class AppLogo extends StatelessWidget {
  final double size;
  const AppLogo({super.key, this.size = 48});
  @override
  Widget build(BuildContext context) => Container(
        width: size,
        height: size,
        decoration: BoxDecoration(color: context.q.hero, borderRadius: BorderRadius.circular(size * .28)),
        child: Icon(Icons.account_balance_wallet_outlined, color: Colors.white, size: size * .5),
      );
}

class Label extends StatelessWidget {
  final String text;
  const Label(this.text, {super.key});
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 8, left: 2),
        child: Text(text, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13.5)),
      );
}

class SectionTitle extends StatelessWidget {
  final String text;
  final Widget? trailing;
  const SectionTitle(this.text, {super.key, this.trailing});
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(2, 20, 2, 10),
        child: Row(children: [
          Expanded(child: Text(text, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 17))),
          ?trailing,
        ]),
      );
}

class CatIcon extends StatelessWidget {
  final String cat;
  final double size;
  const CatIcon(this.cat, {super.key, this.size = 42});
  @override
  Widget build(BuildContext context) {
    final c = catOf(cat);
    final color = Theme.of(context).brightness == Brightness.dark ? Color.lerp(c.color, Colors.white, .25)! : c.color;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(color: color.withValues(alpha: .13), borderRadius: BorderRadius.circular(size * .3)),
      child: Icon(c.icon, color: color, size: size * .5),
    );
  }
}

String relDate(AppState s, DateTime d) {
  final now = DateTime.now();
  if (d.year == now.year && d.month == now.month && d.day == now.day) return s.t('today');
  final y = now.subtract(const Duration(days: 1));
  if (d.year == y.year && d.month == y.month && d.day == y.day) return s.t('yesterday');
  final months = s.t('months_gen').split(',');
  final m = months[d.month - 1];
  return s.lang == 'en' ? '${m.substring(0, 3)} ${d.day}' : '${d.day} $m';
}

class TxTile extends StatelessWidget {
  final Tx tx;
  final VoidCallback? onLongPress;
  const TxTile(this.tx, {super.key, this.onLongPress});
  @override
  Widget build(BuildContext context) {
    final s = context.read<AppState>();
    return InkWell(
      onLongPress: onLongPress,
      borderRadius: BorderRadius.circular(14),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 9),
        child: Row(children: [
          CatIcon(tx.category),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Flexible(
                  child: Text(tx.title.isEmpty ? s.t('cat_${tx.category}') : tx.title,
                      maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700)),
                ),
                if (tx.source == 'applepay')
                  Padding(
                    padding: const EdgeInsets.only(left: 6),
                    child: Icon(Icons.apple, size: 15, color: context.q.muted),
                  ),
              ]),
              const SizedBox(height: 2),
              Text('${s.t('cat_${tx.category}')} · ${relDate(s, tx.date)}',
                  style: TextStyle(color: context.q.muted, fontSize: 12.5)),
            ]),
          ),
          Text(money(tx.signed, sign: true),
              style: TextStyle(fontWeight: FontWeight.w800, color: tx.income ? kGreen : null)),
        ]),
      ),
    );
  }
}

/// Поле суммы для диалогов
Future<double?> askAmount(BuildContext context, String title, {double? initial}) async {
  final s = context.read<AppState>();
  final c = TextEditingController(text: initial == null ? '' : initial.round().toString());
  return showDialog<double>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(title),
      content: TextField(
        controller: c,
        autofocus: true,
        keyboardType: TextInputType.number,
        decoration: const InputDecoration(suffixText: '₸'),
        onSubmitted: (_) => Navigator.pop(ctx, double.tryParse(c.text.replaceAll(RegExp(r'[^0-9.]'), ''))),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx), child: Text(s.t('cancel'))),
        FilledButton(
          style: FilledButton.styleFrom(minimumSize: const Size(100, 44)),
          onPressed: () => Navigator.pop(ctx, double.tryParse(c.text.replaceAll(RegExp(r'[^0-9.]'), ''))),
          child: Text(s.t('save')),
        ),
      ],
    ),
  );
}
