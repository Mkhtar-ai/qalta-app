import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../platform/biometric.dart';

/// PIN-код и Face ID. Хранятся только на этом устройстве (как в банковских
/// приложениях): PIN — в виде хэша с солью, для Face ID — id ключа WebAuthn.
class Security {
  final SharedPreferences prefs;
  final String uid;
  Security(this.prefs, this.uid);

  String _k(String n) => 'qalta.$uid.sec.$n';

  static String hash(String salt, String secret) =>
      sha256.convert(utf8.encode('$salt:$secret')).toString();

  static String newSalt() {
    final r = Random.secure();
    return base64UrlEncode(List.generate(16, (_) => r.nextInt(256)));
  }

  bool get hasPin => prefs.getString(_k('pin')) != null;
  bool get skippedSetup => prefs.getBool(_k('skip')) ?? false;
  int get failures => prefs.getInt(_k('fail')) ?? 0;

  Future<void> setPin(String pin) async {
    final salt = newSalt();
    await prefs.setString(_k('salt'), salt);
    await prefs.setString(_k('pin'), hash(salt, pin));
    await prefs.remove(_k('fail'));
  }

  /// true — PIN верный. Неверные попытки считаются.
  Future<bool> checkPin(String pin) async {
    final salt = prefs.getString(_k('salt')) ?? '';
    final ok = prefs.getString(_k('pin')) == hash(salt, pin);
    if (ok) {
      await prefs.remove(_k('fail'));
    } else {
      await prefs.setInt(_k('fail'), failures + 1);
    }
    return ok;
  }

  Future<void> skipSetup() => prefs.setBool(_k('skip'), true);

  Future<void> clear() async {
    for (final n in ['pin', 'salt', 'fail', 'bio', 'skip']) {
      await prefs.remove(_k(n));
    }
  }

  // ---------- Face ID ----------

  bool get bioEnabled => prefs.getString(_k('bio')) != null;

  Future<bool> enableBio(String name) async {
    final id = await Biometric.register(uid, name);
    if (id == null || id.isEmpty) return false;
    await prefs.setString(_k('bio'), id);
    return true;
  }

  Future<void> disableBio() => prefs.remove(_k('bio'));

  Future<bool> verifyBio() async {
    final id = prefs.getString(_k('bio'));
    if (id == null) return false;
    final ok = await Biometric.verify(id);
    if (ok) await prefs.remove(_k('fail'));
    return ok;
  }
}
