/// В браузере сайты магазинов нельзя читать напрямую (CORS) —
/// цену ищет ИИ (Gemini). Возвращаем null.
const bool canFetchStores = false;

Future<({String body, String finalUrl})?> httpGet(String url) async => null;

Future<String?> httpPostJson(String url, String json, {Map<String, String> headers = const {}}) async => null;
