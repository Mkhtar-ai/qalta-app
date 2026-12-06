import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../state.dart';
import '../theme.dart';
import 'add_tx.dart';
import 'analytics.dart';
import 'chat.dart';
import 'goals.dart';
import 'home.dart';

class Shell extends StatefulWidget {
  const Shell({super.key});
  @override
  State<Shell> createState() => ShellState();
}

class ShellState extends State<Shell> {
  int tab = 0;
  StreamSubscription<String>? _sub;

  @override
  void initState() {
    super.initState();
    _sub = context.read<AppState>().captured.stream.listen((msg) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Row(children: [const Icon(Icons.apple, color: Colors.white), const SizedBox(width: 8), Expanded(child: Text(msg))]),
        duration: const Duration(seconds: 5),
      ));
    });
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }

  void go(int i) => setState(() => tab = i);

  @override
  Widget build(BuildContext context) {
    final t = context.watch<AppState>().t;
    final items = [
      (Icons.home_outlined, Icons.home_rounded, t('home')),
      (Icons.bar_chart_outlined, Icons.bar_chart_rounded, t('analytics')),
      null,
      (Icons.track_changes_outlined, Icons.track_changes, t('goals')),
      (Icons.chat_bubble_outline, Icons.chat_bubble, t('ai_chat')),
    ];
    final pages = [HomeScreen(onTab: go), const AnalyticsScreen(), const SizedBox(), const GoalsScreen(), const ChatScreen()];
    return Scaffold(
      body: IndexedStack(index: tab, children: pages),
      bottomNavigationBar: Container(
        decoration: BoxDecoration(
          color: context.q.card,
          border: Border(top: BorderSide(color: context.q.chip)),
        ),
        child: SafeArea(
          top: false,
          child: SizedBox(
            height: 70,
            child: Row(
              children: [
                for (var i = 0; i < items.length; i++)
                  Expanded(
                    child: items[i] == null
                        ? Center(
                            child: Material(
                              color: context.q.hero,
                              borderRadius: BorderRadius.circular(18),
                              child: InkWell(
                                borderRadius: BorderRadius.circular(18),
                                onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const AddTxScreen())),
                                child: const SizedBox(width: 56, height: 52, child: Icon(Icons.add, color: Colors.white, size: 30)),
                              ),
                            ),
                          )
                        : InkWell(
                            onTap: () => go(i),
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(tab == i ? items[i]!.$2 : items[i]!.$1,
                                    color: tab == i ? context.cs.primary : context.q.muted),
                                const SizedBox(height: 3),
                                Text(items[i]!.$3,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: tab == i ? FontWeight.w700 : FontWeight.w500,
                                      color: tab == i ? context.cs.primary : context.q.muted,
                                    )),
                              ],
                            ),
                          ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
