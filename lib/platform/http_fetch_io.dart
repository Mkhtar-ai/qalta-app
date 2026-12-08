import 'dart:convert';
import 'dart:io';

/// На Android/iOS читаем страницу магазина напрямую.
const bool canFetchStores = true;

const _ua = 'Mozilla/5.0 (Linux; Android 14; Pixel 8) AppleWebKit/537.36 '
    '(KHTML, like Gecko) Chrome/131.0.0.0 Mobile Safari/537.36';

HttpClient _client() => HttpClient()
  ..connectionTimeout = const Duration(seconds: 8)
  ..userAgent = _ua;

Future<String> _read(HttpClientResponse r) async {
  final bytes = await r.fold<List<int>>(<int>[], (a, b) => a..addAll(b));
  return utf8.decode(bytes, allowMalformed: true);
}

/// GET со следованием переадресациям (короткие ссылки из приложений).
Future<({String body, String finalUrl})?> httpGet(String url) async {
  final c = _client();
  try {
    var uri = Uri.parse(url);
    for (var i = 0; i < 6; i++) {
      final req = await c.getUrl(uri);
      req.followRedirects = false;
      req.headers
        ..set(HttpHeaders.acceptHeader, 'text/html,application/xhtml+xml,*/*;q=0.8')
        ..set(HttpHeaders.acceptLanguageHeader, 'ru-RU,ru;q=0.9,kk;q=0.8,en;q=0.7');
      final r = await req.close().timeout(const Duration(seconds: 12));
      if (r.isRedirect || (r.statusCode >= 300 && r.statusCode < 400)) {
        final loc = r.headers.value(HttpHeaders.locationHeader);
        await r.drain<void>();
        if (loc == null) return null;
        uri = uri.resolve(loc);
        continue;
      }
      final body = await _read(r).timeout(const Duration(seconds: 12));
      if (r.statusCode >= 400) return (body: '', finalUrl: uri.toString());
      return (body: body, finalUrl: uri.toString());
    }
    return null;
  } catch (_) {
    return null;
  } finally {
    c.close(force: true);
  }
}

Future<String?> httpPostJson(String url, String json, {Map<String, String> headers = const {}}) async {
  final c = _client();
  try {
    final req = await c.postUrl(Uri.parse(url));
    req.headers
      ..contentType = ContentType.json
      ..set(HttpHeaders.acceptHeader, 'application/json, text/*');
    headers.forEach(req.headers.set);
    req.add(utf8.encode(json));
    final r = await req.close().timeout(const Duration(seconds: 12));
    final body = await _read(r).timeout(const Duration(seconds: 12));
    return r.statusCode < 300 ? body : null;
  } catch (_) {
    return null;
  } finally {
    c.close(force: true);
  }
}
