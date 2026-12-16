import 'package:firebase_core/firebase_core.dart' show FirebaseOptions;
import 'package:flutter/foundation.dart' show defaultTargetPlatform, kIsWeb, TargetPlatform;

class DefaultFirebaseOptions {
  static FirebaseOptions get currentPlatform {
    if (kIsWeb) {
      return web;
    }
    switch (defaultTargetPlatform) {
      case TargetPlatform.android:
        return android;
      case TargetPlatform.iOS:
        return ios;
      default:
        return web;
    }
  }

  static const FirebaseOptions web = FirebaseOptions(
  apiKey: "AIzaSyCZThVdrdlgBAfZBoRQv88wdUQ3-JkPz_k",
  authDomain: "al-fatah-erp.firebaseapp.com",
  projectId: "al-fatah-erp",
  storageBucket: "al-fatah-erp.firebasestorage.app",
  messagingSenderId: "57352480919",
  appId: "1:57352480919:web:514f5c8cfd31436cefe1d2",

  );

  static const FirebaseOptions android = FirebaseOptions(
    apiKey: "AIzaSyCZThVdrdlgBAfZBoRQv88wdUQ3-JkPz_k",
  authDomain: "al-fatah-erp.firebaseapp.com",
  projectId: "al-fatah-erp",
  storageBucket: "al-fatah-erp.firebasestorage.app",
  messagingSenderId: "57352480919",
  appId: "1:57352480919:web:514f5c8cfd31436cefe1d2",
  );

  static const FirebaseOptions ios = FirebaseOptions(
    apiKey: "AIzaSyYOUR_FIREBASE_API_KEY_HERE",
    appId: "1:1234567890:ios:abcdef123456",
    messagingSenderId: "1234567890",
    projectId: "your-academy-project",
    storageBucket: "your-academy-project.appspot.com",
    iosBundleId: "com.example.academicManagementSystem",
  );
}
