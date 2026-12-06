import 'package:flutter_test/flutter_test.dart';
import 'package:qalta/services/kaspi_parser.dart';

void main() {
  void exp(String title, String text, double amount, String merchant, {bool income = false}) {
    final r = parseBankPush(title, text);
    expect(r, isNotNull, reason: '$title | $text');
    expect(r!.amount, amount, reason: text);
    expect(r.income, income, reason: text);
    expect(r.merchant, merchant, reason: text);
  }

  test('покупки', () {
    exp('Kaspi.kz', 'Покупка 1 500 ₸ Coffee Boom', 1500, 'Coffee Boom');
    exp('Kaspi.kz', 'Оплата 2 200 ₸ Magnum', 2200, 'Magnum');
    exp('Покупка', '3 400 ₸ в YANDEX GO. Доступно 25 000 ₸', 3400, 'YANDEX GO');
    exp('Kaspi Gold', 'Баланс 25 000 ₸. Покупка 990 ₸ Netflix', 990, 'Netflix');
    exp('Kaspi.kz', 'Покупка 12 345,50 ₸ Technodom', 12345.5, 'Technodom');
    exp('Kaspi.kz', 'Оплата с Kaspi Gold *1234: -4 800 тг, Cinema Park', 4800, 'Cinema Park');
    exp('Kaspi.kz', 'Сатып алу 1 200 ₸ Small. Қолжетімді 5 000 ₸', 1200, 'Small');
    exp('Kaspi QR', 'Оплата 650 ₸ ИП Шаурма', 650, 'ИП Шаурма');
    exp('Kaspi.kz', 'Перевод 5 000 ₸ Айгерим Б.', 5000, 'Айгерим Б');
  });

  test('поступления', () {
    exp('Kaspi.kz', 'Пополнение 20 000 ₸', 20000, 'Kaspi', income: true);
    exp('Kaspi.kz', 'Перевод от Иван И. 3 000 ₸', 3000, 'Иван И', income: true);
  });

  test('не траты', () {
    expect(parseBankPush('Kaspi.kz', 'Код подтверждения 1234'), isNull);
    expect(parseBankPush('Kaspi.kz', 'Скидки до 30% в Kaspi Магазине'), isNull);
    expect(parseBankPush('Kaspi.kz', 'Ваш баланс 10 000 ₸'), isNull);
    expect(parseBankPush('Kaspi.kz', 'Платёж отклонён: недостаточно средств 5 000 ₸'), isNull);
  });
}
