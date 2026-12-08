// Настройки Firebase (проект qalta-6b9ce). Это публичный конфиг веб-приложения:
// данные защищают правила Firestore (firestore.rules), а не секретность ключа.
// Сборка с --dart-define=QALTA_DEMO=true принудительно включает демо-режим
// (например, для показа внутри Claude, где запросы к серверу заблокированы).

import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';

class DefaultFirebaseOptions {
  static const FirebaseOptions web = FirebaseOptions(
    apiKey: 'AIzaSyCsUPTLcvEXDmCQN2MAAhUns3EJMYgd8AQ',
    appId: '1:586405501500:web:b740e2e6228e2c83d68139',
    messagingSenderId: '586405501500',
    projectId: 'qalta-6b9ce',
    authDomain: 'qalta-6b9ce.firebaseapp.com',
    storageBucket: 'qalta-6b9ce.firebasestorage.app',
    measurementId: 'G-RYNSMCVDRR',
  );

  // Android-приложение kz.qalta.qalta (из google-services.json).
  static const FirebaseOptions android = FirebaseOptions(
    apiKey: 'AIzaSyCAFHI74plYypGncI8Dn6FbcpauxFmRRLM',
    appId: '1:586405501500:android:e774ed19d23ef0f4d68139',
    messagingSenderId: '586405501500',
    projectId: 'qalta-6b9ce',
    storageBucket: 'qalta-6b9ce.firebasestorage.app',
  );

  // iPhone-приложение kz.qalta.qalta (из GoogleService-Info.plist).
  static const FirebaseOptions ios = FirebaseOptions(
    apiKey: 'AIzaSyBKxIccOy9GnY553Y9mLfVJTUoDibvTNSw',
    appId: '1:586405501500:ios:03e0bb71d786cdf6d68139',
    messagingSenderId: '586405501500',
    projectId: 'qalta-6b9ce',
    storageBucket: 'qalta-6b9ce.firebasestorage.app',
    iosClientId: '586405501500-gn3imug17nki1r3buqu7eaug53aje2oj.apps.googleusercontent.com',
    iosBundleId: 'kz.qalta.qalta',
  );

  static FirebaseOptions? get _platform => kIsWeb
      ? web
      : switch (defaultTargetPlatform) {
          TargetPlatform.android => android,
          TargetPlatform.iOS => ios,
          _ => null,
        };

  static const bool forceDemo = bool.fromEnvironment('QALTA_DEMO');

  static bool get isConfigured => !forceDemo && _platform != null;

  static FirebaseOptions get currentPlatform => _platform!;
}
