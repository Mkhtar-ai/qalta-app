import 'dart:js_interop';

// Функции объявлены в web/index.html (window.qaltaBio). Это WebAuthn:
// браузер просит Face ID / Touch ID / отпечаток, ключ хранится в устройстве.
@JS('qaltaBio.available')
external JSPromise<JSBoolean> _available();

@JS('qaltaBio.register')
external JSPromise<JSString> _register(JSString userId, JSString name);

@JS('qaltaBio.verify')
external JSPromise<JSBoolean> _verify(JSString credentialId);

@JS('qaltaBio')
external JSObject? get _bio;

class Biometric {
  static Future<bool> available() async {
    try {
      if (_bio == null) return false;
      return (await _available().toDart).toDart;
    } catch (_) {
      return false;
    }
  }

  static Future<String?> register(String userId, String name) async {
    try {
      return (await _register(userId.toJS, name.toJS).toDart).toDart;
    } catch (_) {
      return null;
    }
  }

  static Future<bool> verify(String credentialId) async {
    try {
      return (await _verify(credentialId.toJS).toDart).toDart;
    } catch (_) {
      return false;
    }
  }
}
