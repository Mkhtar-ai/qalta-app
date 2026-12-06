import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../state.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/kaspi_setup.dart';
import 'settings.dart';
import 'transactions.dart';

class HomeScreen extends StatelessWidget {
  final ValueChanged<int> onTab;
  const HomeScreen({super.key, required this.onTab});

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final t = s.t;
    final st = s.stats;
    final p = s.profile;
    final months = t('months_full').split(',');
    final limitUsed = p.dailyLimit <= 0 ? 0.0 : (st.spentToday / p.dailyLimit).clamp(0.0, 1.0);
    final over = st.limitLeft < 0;
    return SafeArea(
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
        children: [
          Row(children: [
            CircleAvatar(
              radius: 22,
              backgroundColor: context.q.hero,
              child: Text(p.name.isEmpty ? 'Q' : p.name.characters.first.toUpperCase(),
                  style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 18)),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(t('hello'), style: TextStyle(color: context.q.muted, fontSize: 13)),
                Text(p.name.isEmpty ? 'Qalta' : p.name, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 18)),
              ]),
            ),
            if (s.mode == AuthMode.local)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(color: context.q.tipBg, borderRadius: BorderRadius.circular(8)),
                child: Text(t('demo_mode'), style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: kAmber)),
              ),
            IconButton(
              icon: const Icon(Icons.settings_outlined),
              onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const SettingsScreen())),
            ),
          ]),
          const SizedBox(height: 14),
          // Баланс
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(color: context.q.hero, borderRadius: BorderRadius.circular(24)),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Expanded(child: Text(t('total_balance'), style: const TextStyle(color: Colors.white70))),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(color: Colors.white.withValues(alpha: .14), borderRadius: BorderRadius.circular(20)),
                  child: Text(months[DateTime.now().month - 1], style: const TextStyle(color: Colors.white, fontSize: 12)),
                ),
              ]),
              const SizedBox(height: 8),
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(money(st.balance),
                    style: const TextStyle(color: Colors.white, fontSize: 36, fontWeight: FontWeight.w800)),
              ),
              const SizedBox(height: 14),
              Row(children: [
                Expanded(child: _MiniStat(t('incomes'), money(st.monthIncome, sign: true))),
                const SizedBox(width: 10),
                Expanded(child: _MiniStat(t('expenses'), money(-st.monthExpense))),
              ]),
            ]),
          ),
          const KaspiBanner(),
          const SizedBox(height: 12),
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(
              child: QCard(
                onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const SettingsScreen())),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(t('limit_today'), style: TextStyle(color: context.q.muted, fontSize: 12.5)),
                  const SizedBox(height: 6),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text.rich(TextSpan(children: [
                      TextSpan(text: money(st.spentToday, symbol: false), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 18)),
                      TextSpan(text: ' / ${money(p.dailyLimit)}', style: TextStyle(color: context.q.muted, fontSize: 12.5)),
                    ])),
                  ),
                  const SizedBox(height: 10),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(6),
                    child: LinearProgressIndicator(
                      value: limitUsed,
                      minHeight: 6,
                      color: over ? kRed : kAmber,
                      backgroundColor: context.q.chip,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(over ? '${t('over')} ${money(-st.limitLeft)}' : '${t('left')} ${money(st.limitLeft)}',
                      style: TextStyle(color: over ? kRed : context.q.muted, fontSize: 12)),
                ]),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: QCard(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(t('until_payday'), style: TextStyle(color: context.q.muted, fontSize: 12.5)),
                  const SizedBox(height: 6),
                  Text('${st.daysToPayday} ${t('days')}', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 18)),
                  const SizedBox(height: 10),
                  Text.rich(TextSpan(style: TextStyle(color: context.q.muted, fontSize: 12), children: [
                    TextSpan(text: '${t('can_spend')} '),
                    TextSpan(text: money(st.canSpendPerDay), style: TextStyle(fontWeight: FontWeight.w800, color: context.cs.primary)),
                    TextSpan(text: ' ${t('per_day')}'),
                  ])),
                ]),
              ),
            ),
          ]),
          const SizedBox(height: 12),
          QCard(
            color: context.q.tipBg,
            onTap: () => onTab(4),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(color: kAmber, borderRadius: BorderRadius.circular(12)),
                child: const Icon(Icons.auto_awesome, color: Colors.white, size: 20),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(t('ai_tip'), style: const TextStyle(fontWeight: FontWeight.w800)),
                  const SizedBox(height: 4),
                  Text(s.aiTip ?? st.tip(s.lang), style: const TextStyle(fontSize: 13, height: 1.35)),
                ]),
              ),
            ]),
          ),
          SectionTitle(
            t('recent'),
            trailing: TextButton(
              onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const TransactionsScreen())),
              child: Text(t('all')),
            ),
          ),
          QCard(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
            child: s.txs.isEmpty
                ? Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(children: [
                      Text(t('no_tx'), textAlign: TextAlign.center, style: TextStyle(color: context.q.muted)),
                      const SizedBox(height: 10),
                      TextButton.icon(
                        onPressed: s.fillSample,
                        icon: const Icon(Icons.auto_fix_high),
                        label: Text(t('fill_demo')),
                      ),
                    ]),
                  )
                : Column(children: [for (final tx in s.txs.take(5)) TxTile(tx)]),
          ),
        ],
      ),
    );
  }
}

class _MiniStat extends StatelessWidget {
  final String label, value;
  const _MiniStat(this.label, this.value);
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(color: Colors.white.withValues(alpha: .1), borderRadius: BorderRadius.circular(14)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(label, style: const TextStyle(color: Colors.white70, fontSize: 12)),
          const SizedBox(height: 3),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(value, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 17)),
          ),
        ]),
      );
}
