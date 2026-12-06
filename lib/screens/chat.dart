import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../state.dart';
import '../theme.dart';

class ChatScreen extends StatefulWidget {
  const ChatScreen({super.key});
  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  final input = TextEditingController();
  final scroll = ScrollController();

  void _send(AppState s, String text) {
    input.clear();
    s.ask(text);
    _toBottom();
  }

  void _toBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (scroll.hasClients) {
        scroll.animateTo(scroll.position.maxScrollExtent + 200, duration: const Duration(milliseconds: 250), curve: Curves.easeOut);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final t = s.t;
    final msgs = s.chat;
    if (s.aiBusy || msgs.isNotEmpty) _toBottom();
    return SafeArea(
      child: Column(children: [
        Container(
          color: context.q.card,
          padding: const EdgeInsets.fromLTRB(16, 12, 8, 12),
          child: Row(children: [
            Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(color: context.q.hero, borderRadius: BorderRadius.circular(13)),
              child: const Icon(Icons.auto_awesome, color: Colors.white),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(t('advisor'), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 17)),
                Text(t('advisor_sub'), style: TextStyle(color: context.cs.primary, fontSize: 12)),
              ]),
            ),
            if (msgs.isNotEmpty)
              IconButton(tooltip: t('clear_chat'), icon: const Icon(Icons.delete_sweep_outlined), onPressed: s.clearChat),
          ]),
        ),
        Expanded(
          child: ListView(
            controller: scroll,
            padding: const EdgeInsets.all(16),
            children: [
              _Bubble(text: t('chat_welcome'), user: false),
              for (final m in msgs) _Bubble(text: m.text, user: m.fromUser),
              if (s.aiBusy) _Bubble(text: t('thinking'), user: false, faded: true),
            ],
          ),
        ),
        SizedBox(
          height: 44,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            children: [
              for (final k in ['chip_cafe', 'chip_payday', 'chip_goal', 'chip_save'])
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ActionChip(label: Text(t(k)), onPressed: s.aiBusy ? null : () => _send(s, t(k))),
                ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
          child: Row(children: [
            Expanded(
              child: TextField(
                controller: input,
                minLines: 1,
                maxLines: 4,
                textInputAction: TextInputAction.send,
                onSubmitted: (v) => _send(s, v),
                decoration: InputDecoration(
                  hintText: t('ask_hint'),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(26), borderSide: BorderSide.none),
                  enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(26), borderSide: BorderSide.none),
                ),
              ),
            ),
            const SizedBox(width: 8),
            Material(
              color: context.q.hero,
              shape: const CircleBorder(),
              child: IconButton(
                icon: const Icon(Icons.arrow_forward, color: Colors.white),
                onPressed: s.aiBusy ? null : () => _send(s, input.text),
              ),
            ),
          ]),
        ),
      ]),
    );
  }
}

class _Bubble extends StatelessWidget {
  final String text;
  final bool user;
  final bool faded;
  const _Bubble({required this.text, required this.user, this.faded = false});

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: user ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        constraints: BoxConstraints(maxWidth: MediaQuery.sizeOf(context).width.clamp(0, 480) * .8),
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
        decoration: BoxDecoration(
          color: user ? context.q.hero : context.q.card,
          borderRadius: BorderRadius.only(
            topLeft: const Radius.circular(18),
            topRight: const Radius.circular(18),
            bottomLeft: Radius.circular(user ? 18 : 4),
            bottomRight: Radius.circular(user ? 4 : 18),
          ),
        ),
        child: SelectableText(
          text.replaceAll('**', ''),
          style: TextStyle(
            color: user ? Colors.white : (faded ? context.q.muted : null),
            height: 1.38,
            fontStyle: faded ? FontStyle.italic : null,
          ),
        ),
      ),
    );
  }
}
