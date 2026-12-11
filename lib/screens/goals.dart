import 'dart:convert';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../data/repo.dart';
import '../l10n.dart' show lessons;
import '../models.dart';
import '../platform/http_fetch.dart';
import '../services/ai.dart' show BadProductLink;
import '../services/product_link.dart';
import '../services/categorizer.dart';
import '../state.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/goal_image.dart';

class GoalsScreen extends StatelessWidget {
  const GoalsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final t = s.t;
    final saved = s.goals.fold<double>(0, (a, g) => a + g.saved);
    final total = s.goals.fold<double>(0, (a, g) => a + g.price);
    return SafeArea(
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
        children: [
          Row(children: [
            Expanded(child: Text(t('my_goals'), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 26))),
            FilledButton.icon(
              style: FilledButton.styleFrom(minimumSize: const Size(0, 44), padding: const EdgeInsets.symmetric(horizontal: 14)),
              onPressed: () => _openEditor(context),
              icon: const Icon(Icons.add, size: 20),
              label: Text(t('new_goal')),
            ),
          ]),
          const SizedBox(height: 14),
          QCard(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(t('saved_total'), style: TextStyle(color: context.q.muted, fontSize: 12.5)),
              const SizedBox(height: 4),
              Text.rich(TextSpan(children: [
                TextSpan(text: money(saved, symbol: false), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 22)),
                TextSpan(text: '  ${t('of')} ${money(total)}', style: TextStyle(color: context.q.muted)),
              ])),
              const SizedBox(height: 10),
              ClipRRect(
                borderRadius: BorderRadius.circular(6),
                child: LinearProgressIndicator(
                  value: total == 0 ? 0 : saved / total,
                  minHeight: 7,
                  color: context.cs.primary,
                  backgroundColor: context.q.chip,
                ),
              ),
            ]),
          ),
          const SizedBox(height: 12),
          if (s.goals.isEmpty)
            QCard(child: Padding(padding: const EdgeInsets.all(8), child: Text(t('no_goals'), textAlign: TextAlign.center, style: TextStyle(color: context.q.muted)))),
          for (final g in s.goals) ...[
            _GoalCard(g),
            const SizedBox(height: 12),
          ],
          const _LessonCard(),
        ],
      ),
    );
  }
}

void _openEditor(BuildContext context, [Goal? g]) {
  showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (_) => GoalEditor(goal: g),
  );
}

class _GoalCard extends StatefulWidget {
  final Goal g;
  const _GoalCard(this.g);
  @override
  State<_GoalCard> createState() => _GoalCardState();
}

class _GoalCardState extends State<_GoalCard> {
  bool refreshing = false;

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final t = s.t;
    final g = widget.g;
    final months = t('months_gen').split(',');
    final dl = '${g.deadline.day} ${months[g.deadline.month - 1]} ${g.deadline.year}';
    return QCard(
      onTap: () => _openEditor(context, g),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          GoalImage(image: g.image, icon: g.icon, size: g.image.isEmpty ? 44 : 64),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(decodeHtmlEntities(g.title), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
              Text(s.lang == 'kk' ? '$dl ${t('until')}' : '${t('until')} $dl', style: TextStyle(color: context.q.muted, fontSize: 12)),
            ]),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: BoxDecoration(
              color: g.must ? kRed.withValues(alpha: .12) : context.q.chip,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(g.must ? t('must') : t('extra'),
                style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: g.must ? kRed : context.q.muted)),
          ),
        ]),
        const SizedBox(height: 14),
        Row(children: [
          Expanded(
            child: Text.rich(TextSpan(children: [
              TextSpan(text: money(g.saved, symbol: false), style: const TextStyle(fontWeight: FontWeight.w800)),
              TextSpan(text: ' ${t('of')} ${money(g.price)}', style: TextStyle(color: context.q.muted)),
            ])),
          ),
          Text('${(g.progress * 100).round()}%', style: TextStyle(color: context.q.muted, fontWeight: FontWeight.w600)),
        ]),
        const SizedBox(height: 8),
        ClipRRect(
          borderRadius: BorderRadius.circular(6),
          child: LinearProgressIndicator(value: g.progress, minHeight: 7, color: context.cs.primary, backgroundColor: context.q.chip),
        ),
        const SizedBox(height: 10),
        if (g.left > 0)
          Text.rich(TextSpan(style: TextStyle(fontSize: 12.5, color: context.q.muted), children: [
            TextSpan(text: '${t('put_aside')} '),
            TextSpan(text: money(g.perMonth), style: TextStyle(fontWeight: FontWeight.w800, color: context.cs.onSurface)),
            TextSpan(text: ' ${t('per_month')} ${t('or_word')} ${money(g.perDay)} ${t('per_day')}'),
          ])),
        const SizedBox(height: 6),
        Row(children: [
          TextButton.icon(
            style: TextButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 6)),
            onPressed: () async {
              final v = await askAmount(context, t('add_money'));
              if (v != null && v > 0) await s.saveGoal(g.copyWith(saved: g.saved + v));
            },
            icon: const Icon(Icons.add_circle_outline, size: 18),
            label: Text(t('add_money')),
          ),
          const Spacer(),
          if (g.url.isNotEmpty)
            TextButton.icon(
              style: TextButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 6)),
              onPressed: refreshing
                  ? null
                  : () async {
                      if (!s.cloud && !canFetchStores) {
                        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(t('price_needs_ai'))));
                        return;
                      }
                      setState(() => refreshing = true);
                      final messenger = ScaffoldMessenger.of(context);
                      try {
                        final r = await s.ai.findPrice(g.url);
                        if (r.hasPrice) {
                          await s.saveGoal(g.copyWith(price: r.price, priceUpdated: DateTime.now()));
                          messenger.showSnackBar(SnackBar(content: Text('${t('price_updated')}: ${r.approx ? '~' : ''}${money(r.price)}')));
                        } else {
                          messenger.showSnackBar(SnackBar(content: Text(t('price_not_found'))));
                        }
                      } on BadProductLink {
                        messenger.showSnackBar(SnackBar(content: Text(t('bad_link'))));
                      } catch (e) {
                        messenger.showSnackBar(SnackBar(content: Text(t('price_not_found'))));
                        debugPrint('findPrice: $e');
                      }
                      if (mounted) setState(() => refreshing = false);
                    },
              icon: refreshing
                  ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                  : const Icon(Icons.refresh, size: 18),
              label: Text(t('refresh_price')),
            ),
        ]),
      ]),
    );
  }
}

class GoalEditor extends StatefulWidget {
  final Goal? goal;
  const GoalEditor({super.key, this.goal});
  @override
  State<GoalEditor> createState() => _GoalEditorState();
}

class _GoalEditorState extends State<GoalEditor> {
  late final title = TextEditingController(text: decodeHtmlEntities(widget.goal?.title ?? ''));
  late final url = TextEditingController(text: widget.goal?.url ?? '');
  late final price = TextEditingController(text: widget.goal == null ? '' : widget.goal!.price.round().toString());
  late final saved = TextEditingController(text: widget.goal == null ? '' : widget.goal!.saved.round().toString());
  late DateTime deadline = widget.goal?.deadline ?? DateTime.now().add(const Duration(days: 90));
  late bool must = widget.goal?.must ?? true;
  late String icon = widget.goal?.icon ?? 'other';
  late String image = widget.goal?.image ?? '';
  bool finding = false;
  String? info;
  DateTime? priceUpdated;

  String _guessIcon(String s) {
    final l = s.toLowerCase();
    if (RegExp(r'науш|airpods|headphone|құлаққап|наушник').hasMatch(l)) return 'headphones';
    if (RegExp(r'ноут|laptop|macbook|компьют').hasMatch(l)) return 'laptop';
    if (RegExp(r'iphone|телефон|смартфон|samsung|phone|redmi').hasMatch(l)) return 'phone';
    if (RegExp(r'поезд|путеш|travel|билет|саяхат').hasMatch(l)) return 'travel';
    if (RegExp(r'подар|gift|сыйлық').hasMatch(l)) return 'gift';
    return icon;
  }

  Future<void> _findPrice(AppState s) async {
    final t = s.t;
    if (url.text.trim().isEmpty) return;
    if (parseProductLink(url.text) == null) {
      setState(() => info = t('bad_link'));
      return;
    }
    if (!s.cloud && !canFetchStores) {
      setState(() => info = t('price_needs_ai'));
      return;
    }
    setState(() {
      finding = true;
      info = null;
    });
    try {
      final r = await s.ai.findPrice(url.text);
      url.text = r.url; // вместо текста «Поделиться» — чистая ссылка
      if (title.text.trim().isEmpty && r.title.isNotEmpty) title.text = r.title;
      icon = _guessIcon('${title.text} ${r.title}');
      // Фото с сайта ставим, если своего ещё нет.
      if (r.image.isNotEmpty && !image.startsWith('data:')) image = r.image;
      if (r.hasPrice) {
        price.text = r.price.round().toString();
        priceUpdated = DateTime.now();
        info = r.approx
            ? '${t('price_approx')}: ~${money(r.price)} — ${r.title}'
            : '${t('price_found')} (${r.store}): ${money(r.price)} — ${r.title}';
      } else {
        info = r.title.isNotEmpty ? '${t('product_found_no_price')}: ${r.title}' : t('price_not_found');
        if (r.error != null) info = '$info\n(${_short(r.error!)})';
      }
    } on BadProductLink {
      info = t('bad_link');
    } catch (e) {
      info = '${t('price_not_found')}\n(${_short('$e')})';
      debugPrint('findPrice: $e');
    }
    if (mounted) setState(() => finding = false);
  }

  Future<void> _pickPhoto(ImageSource src) async {
    try {
      final f = await ImagePicker().pickImage(source: src, maxWidth: 700, maxHeight: 700, imageQuality: 75);
      if (f == null) return;
      final bytes = await f.readAsBytes();
      final mime = f.mimeType ?? (f.name.toLowerCase().endsWith('.png') ? 'image/png' : 'image/jpeg');
      setState(() => image = 'data:$mime;base64,${base64Encode(bytes)}');
    } catch (e) {
      debugPrint('pickPhoto: $e');
    }
  }

  Widget _photoRow(AppState s) {
    final t = s.t;
    return Row(children: [
      GoalImage(image: image, icon: icon, size: 72),
      const SizedBox(width: 12),
      Expanded(
        child: Wrap(spacing: 6, runSpacing: 4, children: [
          OutlinedButton.icon(
            onPressed: () => _pickPhoto(ImageSource.gallery),
            icon: const Icon(Icons.photo_library_outlined, size: 18),
            label: Text(t('photo_pick')),
          ),
          if (!kIsWeb)
            OutlinedButton.icon(
              onPressed: () => _pickPhoto(ImageSource.camera),
              icon: const Icon(Icons.photo_camera_outlined, size: 18),
              label: Text(t('photo_camera')),
            ),
          if (image.isNotEmpty)
            TextButton(onPressed: () => setState(() => image = ''), child: Text(t('photo_remove'))),
        ]),
      ),
    ]);
  }

  String _short(String e) {
    final one = e.replaceAll(RegExp(r'\s+'), ' ').trim();
    return one.length > 140 ? '${one.substring(0, 140)}…' : one;
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final t = s.t;
    final months = t('months_gen').split(',');
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: ListView(
        shrinkWrap: true,
        padding: const EdgeInsets.fromLTRB(18, 18, 18, 24),
        children: [
          Row(children: [
            Expanded(
              child: Text(widget.goal == null ? t('new_goal') : decodeHtmlEntities(widget.goal!.title),
                  style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 20)),
            ),
            if (widget.goal != null)
              IconButton(
                icon: const Icon(Icons.delete_outline, color: kRed),
                onPressed: () {
                  s.deleteGoal(widget.goal!.id);
                  Navigator.pop(context);
                },
              ),
          ]),
          const SizedBox(height: 14),
          Label(t('store_link')),
          TextField(
            controller: url,
            keyboardType: TextInputType.url,
            decoration: const InputDecoration(hintText: 'https://kaspi.kz/shop/p/…'),
          ),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: finding ? null : () => _findPrice(s),
            icon: finding
                ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                : const Icon(Icons.auto_awesome, color: kAmber),
            label: Text(t('find_price')),
          ),
          if (info != null)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(info!, style: TextStyle(color: context.q.muted, fontSize: 12.5)),
            ),
          const SizedBox(height: 14),
          Label(t('photo')),
          _photoRow(s),
          const SizedBox(height: 14),
          Label(t('goal_name')),
          TextField(
            controller: title,
            onChanged: (v) => setState(() => icon = _guessIcon(v)),
            decoration: const InputDecoration(hintText: 'Наушники'),
          ),
          const SizedBox(height: 14),
          Row(children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Label(t('price')),
                TextField(controller: price, keyboardType: TextInputType.number, decoration: const InputDecoration(suffixText: '₸')),
              ]),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Label(t('saved')),
                TextField(controller: saved, keyboardType: TextInputType.number, decoration: const InputDecoration(suffixText: '₸')),
              ]),
            ),
          ]),
          const SizedBox(height: 14),
          Label(t('deadline')),
          OutlinedButton(
            onPressed: () async {
              final d = await showDatePicker(
                context: context,
                initialDate: deadline,
                firstDate: DateTime.now(),
                lastDate: DateTime.now().add(const Duration(days: 365 * 10)),
              );
              if (d != null) setState(() => deadline = d);
            },
            child: Text('${deadline.day} ${months[deadline.month - 1]} ${deadline.year}'),
          ),
          const SizedBox(height: 14),
          Label(t('priority')),
          Segmented(labels: [t('must'), t('extra')], value: must ? 0 : 1, onChanged: (v) => setState(() => must = v == 0)),
          const SizedBox(height: 14),
          Wrap(spacing: 8, children: [
            for (final e in goalIcons.entries)
              ChoiceChip(
                label: Icon(e.value, size: 20),
                selected: icon == e.key,
                showCheckmark: false,
                onSelected: (_) => setState(() => icon = e.key),
              ),
          ]),
          const SizedBox(height: 20),
          FilledButton(
            onPressed: () async {
              final p = parseAmount(price.text) ?? 0;
              if (title.text.trim().isEmpty || p <= 0) return;
              final g = Goal(
                id: widget.goal?.id ?? Repo.newId(),
                title: title.text.trim(),
                url: url.text.trim(),
                price: p,
                saved: parseAmount(saved.text) ?? 0,
                deadline: deadline,
                must: must,
                icon: icon,
                priceUpdated: priceUpdated ?? widget.goal?.priceUpdated,
                image: image,
              );
              await s.saveGoal(g);
              if (context.mounted) Navigator.pop(context);
            },
            child: Text(t('save')),
          ),
        ],
      ),
    );
  }
}

class _LessonCard extends StatelessWidget {
  const _LessonCard();
  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final t = s.t;
    final done = s.lessonDoneToday;
    final lesson = done ? lessons[(s.profile.lessonIndex - 1) % lessons.length] : s.todayLesson;
    return QCard(
      color: context.q.tipBg,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(child: Text(t('lesson_of_day'), style: const TextStyle(fontWeight: FontWeight.w800))),
          const Icon(Icons.local_fire_department, color: kAmber, size: 18),
          Text(' ${t('streak')} ${s.currentStreak}', style: const TextStyle(color: kAmber, fontWeight: FontWeight.w800, fontSize: 12.5)),
        ]),
        const SizedBox(height: 8),
        Text(lesson[s.lang] ?? lesson['ru']!, style: const TextStyle(height: 1.4, fontSize: 13.5)),
        const SizedBox(height: 8),
        done
            ? Text(t('lesson_done'), style: TextStyle(color: context.cs.primary, fontWeight: FontWeight.w700))
            : TextButton(
                style: TextButton.styleFrom(padding: EdgeInsets.zero),
                onPressed: s.completeLesson,
                child: Text(t('got_it'), style: const TextStyle(fontWeight: FontWeight.w800)),
              ),
      ]),
    );
  }
}
