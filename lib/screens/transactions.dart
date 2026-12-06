import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../state.dart';
import '../theme.dart';
import '../widgets/common.dart';

class TransactionsScreen extends StatelessWidget {
  const TransactionsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    return Scaffold(
      appBar: AppBar(title: Text(s.t('recent'), style: const TextStyle(fontWeight: FontWeight.w800))),
      body: s.txs.isEmpty
          ? Center(child: Text(s.t('no_tx'), style: TextStyle(color: context.q.muted)))
          : ListView.builder(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              itemCount: s.txs.length,
              itemBuilder: (_, i) {
                final tx = s.txs[i];
                return Dismissible(
                  key: ValueKey(tx.id),
                  direction: DismissDirection.endToStart,
                  background: Container(
                    alignment: Alignment.centerRight,
                    padding: const EdgeInsets.only(right: 20),
                    color: kRed.withValues(alpha: .15),
                    child: const Icon(Icons.delete_outline, color: kRed),
                  ),
                  onDismissed: (_) => s.deleteTx(tx.id),
                  child: TxTile(tx),
                );
              },
            ),
    );
  }
}
