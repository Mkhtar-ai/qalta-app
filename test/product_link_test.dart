import 'package:flutter_test/flutter_test.dart';
import 'package:qalta/services/product_link.dart';

void main() {
  group('parseProductLink', () {
    test('plain Kaspi link', () {
      final l = parseProductLink(
          'https://kaspi.kz/shop/p/apple-airpods-pro-2nd-generation-with-wireless-magsafe-charging-case-belyi-113677582/')!;
      expect(l.store, 'Kaspi.kz');
      expect(l.kaspiId, '113677582');
      expect(l.isKaspi, isTrue);
      expect(l.titleHint.toLowerCase(), startsWith('apple airpods pro'));
    });

    test('Kaspi share text from the mobile app', () {
      final l = parseProductLink('Посмотрите, что я нашёл на Kaspi.kz: Наушники Apple AirPods Pro 2 белый\n'
          'https://kaspi.kz/shop/p/naushniki-apple-airpods-pro-2-belyi-113677582/?c=750000000&ref=shared_link')!;
      expect(l.kaspiId, '113677582');
      expect(l.url, 'https://kaspi.kz/shop/p/naushniki-apple-airpods-pro-2-belyi-113677582/?c=750000000');
      expect(l.titleHint, 'Наушники Apple AirPods Pro 2 белый');
    });

    test('link without https and with trailing punctuation', () {
      final l = parseProductLink('вот: kaspi.kz/shop/p/smartfon-apple-iphone-15-128gb-chernyi-113137790/).')!;
      expect(l.kaspiId, '113137790');
      expect(l.url, 'https://kaspi.kz/shop/p/smartfon-apple-iphone-15-128gb-chernyi-113137790/');
    });

    test('mobile subdomain and productId param', () {
      final l = parseProductLink('https://m.kaspi.kz/shop/p/?productId=100500700')!;
      expect(l.kaspiId, '100500700');
      expect(l.host, 'kaspi.kz');
    });

    test('short link has no id but is still a link', () {
      final l = parseProductLink('https://l.kaspi.kz/shop/AbCd12')!;
      expect(l.isKaspi, isTrue);
      expect(l.kaspiId, isNull);
    });

    test('other stores', () {
      expect(parseProductLink('https://www.technodom.kz/p/naushniki-apple-airpods-4-276512')!.store, 'Technodom');
      expect(parseProductLink('https://www.wildberries.kz/catalog/123456789/detail.aspx?utm_source=x&gbraid=1&gclid=2')!.url,
          'https://www.wildberries.kz/catalog/123456789/detail.aspx');
      expect(parseProductLink('https://ozon.kz/product/naushniki-123/')!.store, 'Ozon');
    });

    test('no link', () {
      expect(parseProductLink('наушники'), isNull);
      expect(parseProductLink(''), isNull);
    });
  });

  group('parsers', () {
    test('JSON-LD product', () {
      const html = '''<html><head><title>x</title>
<script type="application/ld+json">{"@context":"https://schema.org","@type":"Product","name":"Наушники Apple AirPods 4",
"offers":{"@type":"AggregateOffer","lowPrice":"79 990","priceCurrency":"KZT"}}</script></head></html>''';
      final r = parseProductHtml(html);
      expect(r.title, 'Наушники Apple AirPods 4');
      expect(r.price, 79990);
    });

    test('Open Graph fallback', () {
      const html = '<meta property="og:title" content="Смартфон Samsung A55 купить в Алматы">'
          '<meta property="product:price:amount" content="189990.00">';
      final r = parseProductHtml(html);
      expect(r.title, 'Смартфон Samsung A55');
      expect(r.price, 189990);
    });

    test('image from og:image and JSON-LD', () {
      expect(
          parseProductHtml('<meta property="og:image" content="//resources.cdn-kaspi.kz/img/m/p/abc.jpg?format=gallery-medium">')
              .image,
          'https://resources.cdn-kaspi.kz/img/m/p/abc.jpg?format=gallery-medium');
      const ld = '<script type="application/ld+json">{"@type":"Product","name":"X","image":["/i/x.png"],'
          '"offers":{"price":1000}}</script>';
      expect(parseProductHtml(ld, baseUrl: 'https://www.technodom.kz/p/x-1').image, 'https://www.technodom.kz/i/x.png');
      expect(parseAiPriceJson('{"title":"A","price":5,"image":"https://cdn.x/a.jpg"}')!.image, 'https://cdn.x/a.jpg');
      expect(parseAiPriceJson('{"title":"A","price":5,"image":"not a url"}')!.image, '');
    });

    test('Kaspi offers → lowest price', () {
      final r = parseKaspiOffers('{"offers":[{"merchantName":"A","price":120000},{"merchantName":"B","price":115500}],"total":2}');
      expect(r.price, 115500);
    });

    test('AI JSON inside code fence', () {
      final r = parseAiPriceJson('```json\n{"title":"AirPods","price":"99 990 ₸"}\n```')!;
      expect(r.price, 99990);
      expect(r.title, 'AirPods');
    });
  });
}
