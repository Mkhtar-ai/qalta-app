import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Связь с Android-службой, которая читает уведомления Kaspi
/// (android/app/src/main/kotlin/kz/qalta/qalta/KaspiListener.kt).
class KaspiBridge {
  static const _ch = MethodChannel('kz.qalta/kaspi');

  /// Только в приложении для Android (не в браузере и не на iPhone).
  static bool get supported => !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  static Future<T?> _call<T>(String m) async {
    if (!supported) return null;
    try {
      return await _ch.invokeMethod<T>(m);
    } catch (_) {
      return null;
    }
  }

  /// Включён ли доступ к уведомлениям для Qalta.
  static Future<bool> isEnabled() async => await _call<bool>('isEnabled') ?? false;
  static Future<void> openSettings() => _call('openSettings');
  static Future<void> openAppInfo() => _call('openAppInfo');
  static Future<int> sdk() async => await _call<int>('sdk') ?? 0;

  static List<Map<String, dynamic>> _list(List? l) =>
      (l ?? const []).map((e) => Map<String, dynamic>.from(e as Map)).toList();

  /// Новые уведомления (очередь очищается).
  static Future<List<Map<String, dynamic>>> takeQueue() async => _list(await _call<List>('takeQueue'));

  /// Последние уведомления Kaspi — чтобы видеть, что именно пришло.
  static Future<List<Map<String, dynamic>>> recent() async => _list(await _call<List>('recent'));

  /// Пока приложение открыто, служба сообщает о новом уведомлении сразу.
  static void listen(VoidCallback onNew) {
    if (!supported) return;
    _ch.setMethodCallHandler((c) async {
      if (c.method == 'new') onNew();
    });
  }
}
