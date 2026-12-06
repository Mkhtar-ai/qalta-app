import 'package:web/web.dart' as web;

/// Убираем ?amount=…&merchant=… из адреса, чтобы при обновлении страницы
/// оплата не записалась второй раз.
void clearQueryFromUrl() {
  final l = web.window.location;
  web.window.history.replaceState(null, '', '${l.origin}${l.pathname}${l.hash}');
}
