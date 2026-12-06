import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models.dart';

/// Хранилище данных пользователя. Две реализации:
/// - LocalRepo — демо-режим, всё в браузере;
/// - CloudRepo — Firestore, у каждого пользователя свои данные.
abstract class Repo {
  Stream<Profile> profile();
  Stream<List<Tx>> txs();
  Stream<List<Goal>> goals();
  Future<void> saveProfile(Profile p);
  Future<void> addTx(Tx t);
  Future<void> deleteTx(String id);
  Future<void> saveGoal(Goal g);
  Future<void> deleteGoal(String id);
  Future<String> captureToken();

  /// Сохраняем почту аккаунта в профиле (в облаке — в Firestore).
  Future<void> saveAccount(String email) async {}

  /// Оплаты, присланные «Командами» iPhone в фоне (только облако).
  Stream<List<Map<String, dynamic>>> inbox() => const Stream.empty();
  Future<void> removeInbox(String id) async {}

  void dispose() {}

  static String newId() {
    final r = Random();
    return DateTime.now().microsecondsSinceEpoch.toRadixString(36) +
        r.nextInt(1 << 30).toRadixString(36);
  }

  static String newToken() {
    final r = Random.secure();
    const a = 'abcdefghijkmnpqrstuvwxyz23456789';
    return List.generate(24, (_) => a[r.nextInt(a.length)]).join();
  }
}

class LocalRepo extends Repo {
  final SharedPreferences prefs;
  final String uid;
  final _p = StreamController<Profile>.broadcast();
  final _t = StreamController<List<Tx>>.broadcast();
  final _g = StreamController<List<Goal>>.broadcast();

  LocalRepo(this.prefs, this.uid);

  String _k(String n) => 'qalta.$uid.$n';

  Profile _profile() {
    final s = prefs.getString(_k('profile'));
    return Profile.fromMap(s == null ? null : jsonDecode(s) as Map<String, dynamic>);
  }

  Map<String, Map<String, dynamic>> _map(String n) {
    final s = prefs.getString(_k(n));
    if (s == null) return {};
    return (jsonDecode(s) as Map<String, dynamic>).map((k, v) => MapEntry(k, v as Map<String, dynamic>));
  }

  List<Tx> _txs() => _map('txs').entries.map((e) => Tx.fromMap(e.key, e.value)).toList()
    ..sort((a, b) => b.date.compareTo(a.date));
  List<Goal> _goals() => _map('goals').entries.map((e) => Goal.fromMap(e.key, e.value)).toList()
    ..sort((a, b) => a.deadline.compareTo(b.deadline));

  Stream<T> _start<T>(StreamController<T> c, T Function() get) async* {
    yield get();
    yield* c.stream;
  }

  @override
  Stream<Profile> profile() => _start(_p, _profile);
  @override
  Stream<List<Tx>> txs() => _start(_t, _txs);
  @override
  Stream<List<Goal>> goals() => _start(_g, _goals);

  @override
  Future<void> saveProfile(Profile p) async {
    await prefs.setString(_k('profile'), jsonEncode(p.toMap()));
    _p.add(p);
  }

  Future<void> _put(String n, String id, Map<String, dynamic>? v) async {
    final m = _map(n);
    if (v == null) {
      m.remove(id);
    } else {
      m[id] = v;
    }
    await prefs.setString(_k(n), jsonEncode(m));
  }

  @override
  Future<void> addTx(Tx t) async {
    await _put('txs', t.id, t.toMap());
    _t.add(_txs());
  }

  @override
  Future<void> deleteTx(String id) async {
    await _put('txs', id, null);
    _t.add(_txs());
  }

  @override
  Future<void> saveGoal(Goal g) async {
    await _put('goals', g.id, g.toMap());
    _g.add(_goals());
  }

  @override
  Future<void> deleteGoal(String id) async {
    await _put('goals', id, null);
    _g.add(_goals());
  }

  @override
  Future<String> captureToken() async {
    var t = prefs.getString(_k('token'));
    if (t == null) {
      t = Repo.newToken();
      await prefs.setString(_k('token'), t);
    }
    return t;
  }

  @override
  void dispose() {
    _p.close();
    _t.close();
    _g.close();
  }
}

class CloudRepo extends Repo {
  final String uid;
  final FirebaseFirestore db = FirebaseFirestore.instance;
  CloudRepo(this.uid);

  DocumentReference<Map<String, dynamic>> get _user => db.collection('users').doc(uid);

  @override
  Stream<Profile> profile() => _user.snapshots().map((s) => Profile.fromMap(s.data()));

  @override
  Stream<List<Tx>> txs() => _user
      .collection('transactions')
      .orderBy('date', descending: true)
      .snapshots()
      .map((q) => q.docs.map((d) => Tx.fromMap(d.id, d.data())).toList());

  @override
  Stream<List<Goal>> goals() => _user
      .collection('goals')
      .orderBy('deadline')
      .snapshots()
      .map((q) => q.docs.map((d) => Goal.fromMap(d.id, d.data())).toList());

  @override
  Future<void> saveProfile(Profile p) => _user.set(p.toMap(), SetOptions(merge: true));

  @override
  Future<void> saveAccount(String email) => _user.set({
        'email': email,
        'lastLogin': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true)).catchError((_) {});

  @override
  Future<void> addTx(Tx t) => _user.collection('transactions').doc(t.id).set(t.toMap());

  @override
  Future<void> deleteTx(String id) => _user.collection('transactions').doc(id).delete();

  @override
  Future<void> saveGoal(Goal g) => _user.collection('goals').doc(g.id).set(g.toMap());

  @override
  Future<void> deleteGoal(String id) => _user.collection('goals').doc(id).delete();

  @override
  Future<String> captureToken() async {
    final ref = _user.collection('private').doc('capture');
    final s = await ref.get();
    final existing = s.data()?['token'] as String?;
    if (existing != null) return existing;
    final t = Repo.newToken();
    await ref.set({'token': t});
    return t;
  }

  @override
  Stream<List<Map<String, dynamic>>> inbox() => _user
      .collection('inbox')
      .snapshots()
      .map((q) => q.docs.map((d) => {...d.data(), '_id': d.id}).toList());

  @override
  Future<void> removeInbox(String id) => _user.collection('inbox').doc(id).delete();
}
