// Настройки Firebase (проект qalta-6b9ce). Это публичный конфиг веб-приложения:
// данные защищают правила Firestore (firestore.rules), а не секретность ключа.
// Сборка с --dart-define=QALTA_DEMO=true принудительно включает демо-режим
// (например, для показа внутри Claude, где запросы к серверу заблокированы).

import 'package:firebase_core/firebase_core.dart';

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

  static const bool forceDemo = bool.fromEnvironment('QALTA_DEMO');

  static bool get isConfigured => !forceDemo && web.apiKey.isNotEmpty && web.projectId.isNotEmpty;

  static FirebaseOptions get currentPlatform => web;
}
