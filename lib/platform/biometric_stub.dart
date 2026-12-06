import 'package:local_auth/local_auth.dart';

/// Нативная биометрия для Android и iOS через пакет local_auth:
/// отпечаток пальца / лицо на Android, Face ID / Touch ID на iPhone.
/// Сам отпечаток никогда не покидает телефон: система только отвечает
/// «да, это владелец» или «нет».
class Biometric {
  static final _auth = LocalAuthentication();

  static Future<bool> available() async {
    try {
      if (!await _auth.isDeviceSupported()) return false;
      if (!await _auth.canCheckBiometrics) return false;
      return (await _auth.getAvailableBiometrics()).isNotEmpty;
    } catch (_) {
      return false;
    }
  }

  static Future<bool> _ask() async {
    try {
      return await _auth.authenticate(
        localizedReason: 'Qalta',
        biometricOnly: true,
        persistAcrossBackgrounding: true,
      );
    } catch (_) {
      return false;
    }
  }

  /// Включение: просим один раз приложить палец / посмотреть в камеру.
  static Future<String?> register(String userId, String name) async {
    if (!await available()) return null;
    return await _ask() ? 'native:$userId' : null;
  }

  /// Спрашивает Face ID / отпечаток. true — проверка пройдена.
  static Future<bool> verify(String credentialId) => _ask();
}
