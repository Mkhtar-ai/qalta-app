import 'package:flutter_test/flutter_test.dart';
import 'package:qalta/services/product_link.dart';

void main() {
  group('decodeHtmlEntities', () {
    test('hex, decimal and named', () {
      expect(decodeHtmlEntities('&#x41A;&#x443;&#x43F;&#x438;&#x442;&#x44C;'), 'Купить');
      expect(decodeHtmlEntities('&#1050;&#1091;&#1087;&#1080;&#1090;&#1100;'), 'Купить');
      expect(decodeHtmlEntities('Tom &amp; Jerry &laquo;x&raquo; a&nbsp;b &ndash; c'), 'Tom & Jerry «x» a b – c');
    });
    test('double encoded and unknown left as is', () {
      expect(decodeHtmlEntities('&amp;#x41A;'), 'К');
      expect(decodeHtmlEntities('AT&T &foo; 5 & 6'), 'AT&T &foo; 5 & 6');
    });
  });

  group('cleanProductTitle', () {
    test('Kaspi og:title from the app share (the reported bug)', () {
      const raw = '&#x41A;&#x443;&#x43F;&#x438;&#x442;&#x44C; &#x428;&#x43B;&#x435;&#x43F;&#x430;&#x43D;&#x446;&#x44B; '
          'adidas &#x441;&#x438;&#x43D;&#x438;&#x439; &#x432; &#x410;&#x43B;&#x43C;&#x430;&#x442;&#x44B; &#x2013; '
          '&#x41C;&#x430;&#x433;&#x430;&#x437;&#x438;&#x43D; &#x43D;&#x430; Kaspi.kz';
      expect(cleanProductTitle(raw), 'Шлепанцы adidas синий');
    });

    const cases = {
      'Купить Шлепанцы adidas синий в Алматы – Магазин на Kaspi.kz': 'Шлепанцы adidas синий',
      'Купить Смартфон Apple iPhone 15 128Gb черный в Астане – Магазин на Kaspi.kz': 'Смартфон Apple iPhone 15 128Gb черный',
      'Наушники Apple AirPods Pro 2 купить по цене 99 990 ₸ в интернет-магазине Wildberries | 123456789':
          'Наушники Apple AirPods Pro 2',
      'Наушники Sony WH-1000XM5 купить на OZON по низкой цене (987654321)': 'Наушники Sony WH-1000XM5',
      'Купить Наушники Apple AirPods 4 в Алматы, Астане | Technodom': 'Наушники Apple AirPods 4',
      'Ноутбук ASUS Vivobook 15 X1504VA купить в Алматы - Sulpak': 'Ноутбук ASUS Vivobook 15 X1504VA',
      'Купить Смартфон Samsung Galaxy A55 8/256GB в Алматы — цена, отзывы | Mechta.kz': 'Смартфон Samsung Galaxy A55 8/256GB',
      'Смартфон Xiaomi Redmi Note 13 купить в Казахстане по низкой цене | Alser': 'Смартфон Xiaomi Redmi Note 13',
      'Amazon.com: Apple AirPods Pro 2 Wireless Earbuds : Electronics': 'Apple AirPods Pro 2 Wireless Earbuds',
      'Пылесос Dyson V15 Detect: цена, характеристики, отзывы': 'Пылесос Dyson V15 Detect',
      'Интернет-магазин Sulpak | Телевизор LG 55UR78006LK': 'Телевизор LG 55UR78006LK',
      'Кроссовки Nike Air Max 90 – купить в интернет-магазине Lamoda': 'Кроссовки Nike Air Max 90',
      'Наушники Apple AirPods Pro 2 белый': 'Наушники Apple AirPods Pro 2 белый',
      'Чехол для iPhone в коже, черный': 'Чехол для iPhone в коже, черный',
      'Рамка для фото 10x15': 'Рамка для фото 10x15',
    };
    cases.forEach((raw, want) {
      test(raw, () => expect(cleanProductTitle(raw), want));
    });

    test('never returns empty for a non-empty title', () {
      expect(cleanProductTitle('Купить'), isNotEmpty);
      expect(cleanProductTitle(''), '');
    });
  });

  group('parseProductHtml', () {
    test('og:title with hex entities is decoded and cleaned', () {
      const html = '<html><head><meta property="og:title" content="&#x41A;&#x443;&#x43F;&#x438;&#x442;&#x44C; '
          'Lego City 60337 &#x432; &#x410;&#x43B;&#x43C;&#x430;&#x442;&#x44B; &#x2013; &#x41C;&#x430;&#x433;&#x430;'
          '&#x437;&#x438;&#x43D; &#x43D;&#x430; Kaspi.kz">'
          '<meta property="og:image" content="https://resources.cdn-kaspi.kz/img/m/p/x.jpg?a=1&amp;b=2"></head></html>';
      final r = parseProductHtml(html);
      expect(r.title, 'Lego City 60337');
      expect(r.image, 'https://resources.cdn-kaspi.kz/img/m/p/x.jpg?a=1&b=2');
    });

    test('JSON-LD Product name wins over og:title', () {
      const html = '<meta property="og:title" content="Купить что-то в Алматы – Магазин на Kaspi.kz">'
          '<script type="application/ld+json">{"@type":"Product","name":"Шлепанцы adidas Adilette Aqua",'
          '"offers":{"price":18990}}</script>';
      final r = parseProductHtml(html);
      expect(r.title, 'Шлепанцы adidas Adilette Aqua');
      expect(r.price, 18990);
    });

    test('<title> fallback with decimal entities', () {
      const html = '<title>&#1053;&#1072;&#1091;&#1096;&#1085;&#1080;&#1082;&#1080; JBL Tune 520BT | Technodom</title>';
      expect(parseProductHtml(html).title, 'Наушники JBL Tune 520BT');
    });
  });
}
