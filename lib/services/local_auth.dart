import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../data/repo.dart';
import 'security.dart';

/// Ошибка входа с тем же кодом, что и у Firebase (для одинаковых сообщений).
class AuthError implements Exception {
  final String code;
  AuthError(this.code);
  @override
  String toString() => code;
}

final _emailRe = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');

void validateCredentials(String email, String pass, {String? name}) {
  if (name != null && name.trim().isEmpty) throw AuthError('missing-name');
  if (!_emailRe.hasMatch(email.trim())) throw AuthError('invalid-email');
  if (pass.length < 6) throw AuthError('weak-password');
}

/// Демо-режим (пока Firebase не подключён): аккаунты по почте и паролю
/// хранятся в этом браузере. Пароль хранится только в виде хэша.
class LocalAccounts {
  final SharedPreferences prefs;
  LocalAccounts(this.prefs);

  static const _key = 'qalta.accounts';

  Map<String, dynamic> _all() {
    final s = prefs.getString(_key);
    return s == null ? {} : jsonDecode(s) as Map<String, dynamic>;
  }

  /// Возвращает id нового пользователя.
  Future<String> register(String name, String email, String pass) async {
    validateCredentials(email, pass, name: name);
    final all = _all();
    final key = email.trim().toLowerCase();
    if (all.containsKey(key)) throw AuthError('email-already-in-use');
    final salt = Security.newSalt();
    final id = 'u_${Repo.newId()}';
    all[key] = {'id': id, 'salt': salt, 'hash': Security.hash(salt, pass), 'name': name.trim()};
    await prefs.setString(_key, jsonEncode(all));
    return id;
  }

  /// Возвращает id пользователя, если почта и пароль верные.
  String signIn(String email, String pass) {
    final key = email.trim().toLowerCase();
    if (!_emailRe.hasMatch(key)) throw AuthError('invalid-email');
    final a = _all()[key] as Map<String, dynamic>?;
    if (a == null || a['hash'] != Security.hash(a['salt'] as String, pass)) {
      throw AuthError('invalid-credential');
    }
    return a['id'] as String;
  }

  String emailOf(String id) {
    for (final e in _all().entries) {
      if ((e.value as Map)['id'] == id) return e.key;
    }
    return '';
  }
}
