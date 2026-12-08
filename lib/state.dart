import 'package:flutter/foundation.dart';
import 'dart:async';
import 'dart:convert';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'data/repo.dart';
import 'firebase_options.dart';
import 'l10n.dart';
import 'models.dart';
import 'platform/url_clean.dart';
import 'services/ai.dart';
import 'services/categorizer.dart';
import 'services/insights.dart';
import 'services/local_auth.dart';
import 'services/security.dart';
import 'platform/biometric.dart';
import 'platform/kaspi.dart';
import 'services/kaspi_parser.dart';
import 'theme.dart';

enum AuthMode { loading, signedOut, local, cloud }

/// Оплата, пришедшая из «Команд» iPhone (по ссылке или в фоне).
/// Оплата, пришедшая автоматически: из «Команд» iPhone или из уведомления Kaspi.
class Capture {
  final String amount;
  final String merchant;
  final String source; // applepay | kaspi
  final bool income;
  final DateTime? date;
  Capture(this.amount, this.merchant, {this.source = 'applepay', this.income = false, this.date});
}

class AppState extends ChangeNotifier {
  final SharedPreferences prefs;
  final bool cloud; // Firebase подключён
  late final Ai ai = Ai(online: cloud);

  AuthMode mode = AuthMode.loading;
  String uid = '';
  String email = '';
  Repo? repo;
  Profile profile = const Profile();
  List<Tx> txs = [];
  List<Goal> goals = [];
  List<ChatMsg> chat = [];
  bool aiBusy = false;
  String? aiTip;
  Capture? pendingCapture;
  final captured = StreamController<String>.broadcast(); // сообщения для SnackBar
  final _subs = <StreamSubscription>[];
  final _inboxSeen = <String>{};
  bool kaspiOn = false; // Android: доступ к уведомлениям включён
  bool _kaspiBusy = false;

  // ---------- защита: PIN и Face ID ----------
  Security? security;
  bool locked = false; // показываем экран PIN
  bool needPinSetup = false; // предлагаем придумать PIN после входа
  bool bioAvailable = false;
  DateTime? _hiddenAt;
  late final AppLifecycleListener _life = AppLifecycleListener(
    onHide: () => _hiddenAt = DateTime.now(),
    onShow: () {
      refreshKaspi();
      drainKaspi();
      final h = _hiddenAt;
      _hiddenAt = null;
      // Если приложение было свёрнуто больше минуты — снова спрашиваем PIN.
      if (h != null && DateTime.now().difference(h).inSeconds >= 60 && (security?.hasPin ?? false) && repo != null) {
        locked = true;
        notifyListeners();
      }
    },
  );
  late final LocalAccounts accounts = LocalAccounts(prefs);

  AppState(this.prefs, {required this.cloud}) {
    _readCaptureFromUrl();
    _life;
    KaspiBridge.listen(drainKaspi);
    refreshKaspi();
    Biometric.available().then((v) {
      bioAvailable = v;
      notifyListeners();
    });
    if (cloud) {
      FirebaseAuth.instance.authStateChanges().listen((u) {
        if (u == null) {
          _clear();
          mode = AuthMode.signedOut;
          notifyListeners();
        } else {
          _open(CloudRepo(u.uid), u.uid, u.email ?? '', AuthMode.cloud, displayName: u.displayName);
        }
      });
    } else {
      final local = prefs.getString('qalta.localUser');
      if (local != null) {
        _open(LocalRepo(prefs, local), local, accounts.emailOf(local), AuthMode.local);
      } else {
        mode = AuthMode.signedOut;
      }
    }
  }

  // ---------- язык / тема ----------

  String get lang => mode == AuthMode.cloud || mode == AuthMode.local
      ? profile.lang
      : (prefs.getString('qalta.lang') ?? 'ru');

  String t(String key) => tr(lang, key);

  ThemeMode get themeMode => switch (profile.theme) {
        'light' => ThemeMode.light,
        'dark' => ThemeMode.dark,
        _ => ThemeMode.system,
      };

  Future<void> setLang(String l) async {
    await prefs.setString('qalta.lang', l);
    if (repo != null) {
      await saveProfile(profile.copyWith(lang: l));
    } else {
      notifyListeners();
    }
  }

  Stats get stats => Stats(txs, profile, goals);

  // ---------- вход ----------

  Future<void> signIn(String email, String pass) async {
    if (!cloud) {
      final id = accounts.signIn(email, pass);
      await prefs.setString('qalta.localUser', id);
      _open(LocalRepo(prefs, id), id, email.trim().toLowerCase(), AuthMode.local);
      return;
    }
    await FirebaseAuth.instance.signInWithEmailAndPassword(email: email.trim(), password: pass);
  }

  Future<void> register(String name, String email, String pass) async {
    validateCredentials(email, pass, name: name);
    _pendingName = name.trim();
    if (!cloud) {
      final id = await accounts.register(name, email, pass);
      await prefs.setString('qalta.localUser', id);
      _open(LocalRepo(prefs, id), id, email.trim().toLowerCase(), AuthMode.local);
      return;
    }
    final c = await FirebaseAuth.instance.createUserWithEmailAndPassword(email: email.trim(), password: pass);
    await c.user?.updateDisplayName(name.trim());
    await c.user?.sendEmailVerification().catchError((_) {});
    final r = repo;
    if (r != null && profile.name.isEmpty) {
      await r.saveProfile(profile.copyWith(name: name.trim(), lang: lang));
    }
  }

  String? _pendingName;

  Future<void> google() async {
    if (kIsWeb) {
      await FirebaseAuth.instance.signInWithPopup(GoogleAuthProvider());
    } else {
      // На телефоне вход через Google открывается во встроенном браузере.
      await FirebaseAuth.instance.signInWithProvider(GoogleAuthProvider());
    }
  }

  Future<void> resetPassword(String email) async {
    if (!cloud) throw AuthError('demo-reset');
    if (email.trim().isEmpty) throw AuthError('invalid-email');
    await FirebaseAuth.instance.sendPasswordResetEmail(email: email.trim());
  }

  /// Быстрый вход без регистрации (только демо-режим).
  Future<void> demo(String name) async {
    const id = 'local';
    await prefs.setString('qalta.localUser', id);
    _open(LocalRepo(prefs, id), id, '', AuthMode.local);
    if (profile.name.isEmpty) {
      await saveProfile(profile.copyWith(name: name.isEmpty ? 'Мұхтар' : name, lang: prefs.getString('qalta.lang') ?? 'ru'));
    }
  }

  // ---------- PIN / Face ID ----------

  Future<bool> unlockWithPin(String pin) async {
    final sec = security;
    if (sec == null) return false;
    final ok = await sec.checkPin(pin);
    if (ok) {
      locked = false;
      notifyListeners();
    } else if (sec.failures >= 5) {
      // 5 неверных попыток — выходим из аккаунта, вход снова по паролю.
      await forgotPin();
    }
    return ok;
  }

  Future<bool> unlockWithBio() async {
    final ok = await (security?.verifyBio() ?? Future.value(false));
    if (ok) {
      locked = false;
      notifyListeners();
    }
    return ok;
  }

  Future<void> setPin(String pin) async {
    await security?.setPin(pin);
    needPinSetup = false;
    locked = false;
    notifyListeners();
  }

  Future<void> skipPinSetup() async {
    await security?.skipSetup();
    needPinSetup = false;
    notifyListeners();
  }

  Future<void> removePin() async {
    await security?.clear();
    await security?.skipSetup();
    notifyListeners();
  }

  Future<bool> enableBio() async {
    final ok = await (security?.enableBio(profile.name.isEmpty ? email : profile.name) ?? Future.value(false));
    notifyListeners();
    return ok;
  }

  Future<void> disableBio() async {
    await security?.disableBio();
    notifyListeners();
  }

  /// «Забыли PIN?» — сбрасываем PIN на этом устройстве и выходим.
  Future<void> forgotPin() async {
    await security?.clear();
    await logout();
  }

  Future<void> logout() async {
    if (mode == AuthMode.cloud) {
      await FirebaseAuth.instance.signOut();
    } else {
      await prefs.remove('qalta.localUser');
      _clear();
      mode = AuthMode.signedOut;
      notifyListeners();
    }
  }

  void _clear() {
    for (final s in _subs) {
      s.cancel();
    }
    _subs.clear();
    repo?.dispose();
    repo = null;
    security = null;
    locked = false;
    needPinSetup = false;
    txs = [];
    goals = [];
    chat = [];
    profile = Profile(lang: prefs.getString('qalta.lang') ?? 'ru');
    aiTip = null;
  }

  void _open(Repo r, String id, String mail, AuthMode m, {String? displayName}) {
    _clear();
    repo = r;
    uid = id;
    email = mail;
    mode = m;
    final sec = security = Security(prefs, id);
    locked = sec.hasPin;
    needPinSetup = !sec.hasPin && !sec.skippedSetup;
    if (mail.isNotEmpty) r.saveAccount(mail);
    _loadChat();
    var first = true;
    _subs.add(r.profile().listen((p) async {
      profile = p;
      if (first) {
        first = false;
        final name = p.name.isEmpty ? (_pendingName ?? displayName ?? '') : p.name;
        if (p.name.isEmpty && name.isNotEmpty) {
          await r.saveProfile(p.copyWith(name: name, lang: prefs.getString('qalta.lang') ?? p.lang));
        }
      }
      notifyListeners();
    }));
    _subs.add(r.txs().listen((l) {
      txs = l;
      notifyListeners();
      _maybeTip();
    }));
    _subs.add(r.goals().listen((l) {
      goals = l;
      notifyListeners();
    }));
    _subs.add(r.inbox().listen((items) async {
      for (final it in items) {
        final id = it['_id'] as String;
        if (!_inboxSeen.add(id)) continue;
        await addCaptured(Capture('${it['amount'] ?? ''}', '${it['merchant'] ?? ''}'));
        await r.removeInbox(id);
      }
    }));
    notifyListeners();
    final pc = pendingCapture;
    if (pc != null) {
      pendingCapture = null;
      Future.delayed(const Duration(milliseconds: 600), () => addCaptured(pc));
    }
    Future.delayed(const Duration(milliseconds: 900), drainKaspi);
  }

  // ---------- данные ----------

  Future<void> saveProfile(Profile p) async {
    profile = p;
    notifyListeners();
    await repo?.saveProfile(p);
  }

  Future<void> addTx(Tx t) => repo!.addTx(t);
  Future<void> deleteTx(String id) => repo!.deleteTx(id);
  Future<void> saveGoal(Goal g) => repo!.saveGoal(g);
  Future<void> deleteGoal(String id) => repo!.deleteGoal(id);

  // ---------- автозапись оплат (Apple Pay через «Команды») ----------

  void _readCaptureFromUrl() {
    final q = Uri.base.queryParameters;
    final a = q['amount'] ?? q['a'];
    if (a != null && a.isNotEmpty) {
      pendingCapture = Capture(a, q['merchant'] ?? q['m'] ?? '');
      clearQueryFromUrl();
    }
  }

  Future<void> addCaptured(Capture c) async {
    final amount = parseAmount(c.amount);
    if (amount == null || amount <= 0 || repo == null) return;
    final fallback = c.source == 'kaspi' ? 'Kaspi' : 'Apple Pay';
    final title = c.merchant.trim().isEmpty ? fallback : c.merchant.trim();
    final cat = await ai.categorize(title, income: c.income);
    await addTx(Tx(
      id: Repo.newId(),
      amount: amount,
      income: c.income,
      category: cat,
      title: title,
      date: c.date ?? DateTime.now(),
      source: c.source,
    ));
    captured.add('${t('captured')}: $title ${money(c.income ? amount : -amount, sign: c.income)} · ${t('cat_$cat')}');
  }

  // ---------- автозапись оплат Kaspi (Android, уведомления) ----------

  Future<void> refreshKaspi() async {
    if (!KaspiBridge.supported) return;
    final v = await KaspiBridge.isEnabled();
    if (v != kaspiOn) {
      kaspiOn = v;
      notifyListeners();
    }
  }

  /// Забираем накопленные уведомления Kaspi и записываем траты.
  Future<void> drainKaspi() async {
    if (!KaspiBridge.supported || repo == null || _kaspiBusy) return;
    _kaspiBusy = true;
    try {
      final items = await KaspiBridge.takeQueue();
      for (final it in items) {
        final title = '${it['title'] ?? ''}';
        final text = '${it['text'] ?? ''}';
        var p = parseBankPush(title, text);
        if (p == null && hasTengeAmount('$title $text')) p = await ai.parseBankPushAi(title, text);
        if (p == null) continue;
        final ms = it['time'];
        await addCaptured(Capture(
          p.amount.toString(),
          p.merchant,
          source: 'kaspi',
          income: p.income,
          date: ms is int && ms > 0 ? DateTime.fromMillisecondsSinceEpoch(ms) : null,
        ));
      }
    } finally {
      _kaspiBusy = false;
    }
  }

  // ---------- ИИ-чат ----------

  void _loadChat() {
    final s = prefs.getString('qalta.$uid.chat');
    if (s != null) {
      chat = (jsonDecode(s) as List).map((e) => ChatMsg.fromMap(e as Map<String, dynamic>)).toList();
    }
  }

  Future<void> _saveChat() =>
      prefs.setString('qalta.$uid.chat', jsonEncode(chat.reversed.take(60).toList().reversed.map((m) => m.toMap()).toList()));

  Future<void> ask(String q) async {
    if (q.trim().isEmpty || aiBusy) return;
    final history = List<ChatMsg>.from(chat);
    chat.add(ChatMsg(true, q.trim()));
    aiBusy = true;
    notifyListeners();
    try {
      final a = await ai.answer(history: history, question: q.trim(), stats: stats, lang: lang);
      chat.add(ChatMsg(false, a.isEmpty ? '…' : a));
    } catch (e) {
      debugPrint('ai.answer: $e');
      chat.add(ChatMsg(false, t('ai_unavailable')));
    }
    aiBusy = false;
    notifyListeners();
    await _saveChat();
  }

  Future<void> clearChat() async {
    chat = [];
    notifyListeners();
    await _saveChat();
  }

  bool _tipRequested = false;
  Future<void> _maybeTip() async {
    if (_tipRequested || !cloud || txs.length < 3) return;
    _tipRequested = true;
    final today = DateTime.now().toIso8601String().substring(0, 10);
    final key = 'qalta.$uid.tip.$today.$lang';
    final cached = prefs.getString(key);
    if (cached != null) {
      aiTip = cached;
      notifyListeners();
      return;
    }
    try {
      final tip = await ai.dailyTip(stats, lang);
      if (tip != null && tip.isNotEmpty) {
        aiTip = tip;
        await prefs.setString(key, tip);
        notifyListeners();
      }
    } catch (_) {}
  }

  // ---------- уроки ----------

  String get todayKey => DateTime.now().toIso8601String().substring(0, 10);
  bool get lessonDoneToday => profile.lastLesson == todayKey;
  int get currentStreak {
    if (profile.lastLesson.isEmpty) return 0;
    final last = DateTime.parse(profile.lastLesson);
    final diff = DateTime.now().difference(DateTime(last.year, last.month, last.day)).inDays;
    return diff <= 1 ? profile.streak : 0;
  }

  Map<String, String> get todayLesson => lessons[profile.lessonIndex % lessons.length];

  Future<void> completeLesson() async {
    if (lessonDoneToday) return;
    await saveProfile(profile.copyWith(
      streak: currentStreak + 1,
      lastLesson: todayKey,
      lessonIndex: profile.lessonIndex + 1,
    ));
  }

  // ---------- пример данных для демонстрации ----------

  Future<void> fillSample() async {
    final now = DateTime.now();
    final r = repo!;
    await saveProfile(profile.copyWith(startBalance: 150000, dailyLimit: 6000, payday: 15));
    // (сколько месяцев назад, день месяца, сумма, доход?, категория, название)
    final sample = <(int, int, double, bool, String, String)>[];
    for (var m = 5; m >= 0; m--) {
      sample.add((m, 1, 85000 + m * 3000.0, true, 'salary', 'Подработка'));
      sample.add((m, 15, 42000, true, 'stipend', 'Стипендия'));
      sample.add((m, 2, 45000, false, 'home', 'Аренда комнаты'));
      sample.add((m, 3, 9000 + m * 400.0, false, 'food', 'Magnum'));
      sample.add((m, 12, 7400 + m * 300.0, false, 'food', 'Small'));
      sample.add((m, 21, 8200 + m * 200.0, false, 'food', 'Magnum'));
      sample.add((m, 6, 6100 - m * 300.0, false, 'cafe', 'Coffee Boom'));
      sample.add((m, 18, 5200, false, 'cafe', 'Столовая в универе'));
      sample.add((m, 9, 2400, false, 'transport', 'Yandex Go'));
      sample.add((m, 1, 1800, false, 'transport', 'Onay'));
      sample.add((m, 8, 4990, false, 'phone', 'Beeline'));
      sample.add((m, 24, 3500 + m * 500.0, false, 'fun', 'Kinopark'));
      if (m.isEven) sample.add((m, 26, 14990, false, 'clothes', 'LC Waikiki'));
    }
    sample.add((0, now.day, 1200, false, 'transport', 'Такси'));
    sample.add((0, now.day, 2300, false, 'cafe', 'Coffee Boom'));
    for (final x in sample) {
      final d = DateTime(now.year, now.month - x.$1, x.$2, 9 + x.$2 % 10, 15);
      if (d.isAfter(now)) continue;
      await r.addTx(Tx(id: Repo.newId(), amount: x.$3, income: x.$4, category: x.$5, title: x.$6, date: d));
    }
    await r.saveGoal(Goal(
      id: Repo.newId(),
      title: 'Наушники',
      price: 45000,
      saved: 15000,
      deadline: DateTime(now.year + (now.month >= 3 ? 1 : 0), 3, 1),
      must: true,
      icon: 'headphones',
    ));
    await r.saveGoal(Goal(
      id: Repo.newId(),
      title: 'Ноутбук для учёбы',
      price: 365000,
      saved: 71000,
      deadline: DateTime(now.year + 1, 9, 1),
      must: false,
      icon: 'laptop',
    ));
  }

  @override
  void dispose() {
    _clear();
    _life.dispose();
    captured.close();
    super.dispose();
  }
}

/// Для удобства: строка перевода из контекста не нужна — берём через Provider.
bool get firebaseConfigured => DefaultFirebaseOptions.isConfigured;
