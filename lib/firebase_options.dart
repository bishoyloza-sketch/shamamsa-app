// إعدادات مشروع Firebase (shamamsa-zaher). المفاتيح دي عامة وبتتحط في أي تطبيق، والحماية في قواعد Firestore.
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';

class DefaultFirebaseOptions {
  static FirebaseOptions get currentPlatform => kIsWeb ? web : android;

  static const web = FirebaseOptions(
    apiKey: 'AIzaSyBq6yZIIFDlyL6yiJNeOrWEf4OAI9O0W9o',
    appId: '1:936009497232:web:2f59ea3018442f1db53615',
    messagingSenderId: '936009497232',
    projectId: 'shamamsa-zaher',
    authDomain: 'shamamsa-zaher.firebaseapp.com',
    storageBucket: 'shamamsa-zaher.firebasestorage.app',
  );

  static const android = FirebaseOptions(
    apiKey: 'AIzaSyBq6yZIIFDlyL6yiJNeOrWEf4OAI9O0W9o',
    appId: '1:936009497232:android:c3b62b65f164364eb53615',
    messagingSenderId: '936009497232',
    projectId: 'shamamsa-zaher',
    storageBucket: 'shamamsa-zaher.firebasestorage.app',
  );
}
