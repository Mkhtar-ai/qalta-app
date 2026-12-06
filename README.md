# Qalta — финансовый помощник с ИИ

Flutter-приложение: веб (https://qalta-6b9ce.web.app), Android и iOS из одного кода.

## Что умеет
- Вход и регистрация (Firebase Auth: почта/пароль и Google). Без Firebase — демо-режим, данные в браузере.
- Главная: баланс, доходы/расходы месяца, дневной лимит, сколько можно тратить до стипендии, совет ИИ.
- Новая операция: ИИ сам определяет категорию по названию магазина.
- Аналитика: категории (кольцо), доходы и расходы за 6 месяцев, вывод.
- ИИ-советник (Gemini через Firebase AI Logic): отвечает по вашим реальным данным.
- Цели: ссылка на товар (Kaspi и др.) → ИИ находит текущую цену; если не вышло — цена вручную. Сколько откладывать в месяц/день, важность, финансовый урок дня со стриком.
- Автозапись оплат Apple Pay через «Команды» iPhone (автоматизация «Транзакция»): по ссылке или в фоне.
- Языки: қазақша / русский / English. Тёмная и светлая тема.

## Android (APK)
Каждый push в `main` запускает GitHub Actions (`.github/workflows/android.yml`):
собирается `Qalta.apk` и выкладывается в Releases → последняя сборка всегда здесь:
`https://github.com/<владелец>/qalta-app/releases/latest`.
Подпись: секреты репозитория `QALTA_KEYSTORE_B64` (keystore в base64) и `QALTA_KEY_PASSWORD`, alias `qalta`.
Package name: `kz.qalta.qalta`. Вход по отпечатку — пакет `local_auth`.

Локально: `flutter build apk --release` (нужен Android SDK).

## Запуск
```
flutter pub get
flutter run -d chrome
flutter build web --release --no-web-resources-cdn
```

## Подключение Firebase (бесплатный план Spark)
1. https://console.firebase.google.com → «Создать проект» (Google Analytics можно выключить).
2. Build → Authentication → Get started → включить «Email/Password» и «Google».
3. Build → Firestore Database → Create database (режим production, регион eur3 или ближайший).
   Вкладка Rules → вставить содержимое `firestore.rules` → Publish.
4. Build → AI Logic → Get started → выбрать **Gemini Developer API** (бесплатно).
5. Project settings → Your apps → значок `</>` (Web) → зарегистрировать приложение →
   скопировать `firebaseConfig` и вставить значения в `lib/firebase_options.dart`.
6. Хостинг: `npm i -g firebase-tools && firebase login && firebase use --add && flutter build web --release --no-web-resources-cdn && firebase deploy`.
   Сайт будет на `https://<project-id>.web.app`.

## Устройство кода
- `lib/state.dart` — состояние приложения, вход, автозапись оплат.
- `lib/data/repo.dart` — хранилище: `LocalRepo` (демо) и `CloudRepo` (Firestore).
- `lib/services/ai.dart` — Gemini: чат, категории, цена по ссылке. Модель — `kGeminiModel`.
- `lib/services/insights.dart` — подсчёты и советы без ИИ.
- `lib/services/categorizer.dart` — словарь магазинов Казахстана → категории.
- `lib/l10n.dart` — все тексты на трёх языках и финансовые уроки.
- `lib/screens/` — экраны.
