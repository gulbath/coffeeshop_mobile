// Generated Firebase options for project `lima-coffeeshop`.
// ignore_for_file: type=lint
import 'package:firebase_core/firebase_core.dart' show FirebaseOptions;
import 'package:flutter/foundation.dart'
    show defaultTargetPlatform, kIsWeb, TargetPlatform;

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
      case TargetPlatform.macOS:
        return ios;
      case TargetPlatform.windows:
        return web;
      case TargetPlatform.linux:
        return web;
      default:
        throw UnsupportedError(
          'DefaultFirebaseOptions are not supported for this platform.',
        );
    }
  }

  static const FirebaseOptions web = FirebaseOptions(
    apiKey: 'AIzaSyAJPHxQRBMpmvZf5cxTaDJdpYYsFQYNd1Q',
    appId: '1:9109226242:web:b7933ca1a8c46179c7381b',
    messagingSenderId: '9109226242',
    projectId: 'lima-coffeeshop',
    authDomain: 'lima-coffeeshop.firebaseapp.com',
    storageBucket: 'lima-coffeeshop.firebasestorage.app',
    measurementId: 'G-QDSZPJJR09',
  );

  static const FirebaseOptions android = FirebaseOptions(
    apiKey: 'AIzaSyAodosbEW51em3CcTSf9Vs_ttNmve73P7A',
    appId: '1:9109226242:android:02a7c3123717eccec7381b',
    messagingSenderId: '9109226242',
    projectId: 'lima-coffeeshop',
    storageBucket: 'lima-coffeeshop.firebasestorage.app',
  );

  static const FirebaseOptions ios = FirebaseOptions(
    apiKey: 'AIzaSyD_PRrF_4PdrlpfHIcBTFcf0wuR_HqjkGU',
    appId: '1:9109226242:ios:bd5a8dbf5ec1021ec7381b',
    messagingSenderId: '9109226242',
    projectId: 'lima-coffeeshop',
    storageBucket: 'lima-coffeeshop.firebasestorage.app',
    iosBundleId: 'com.coffeeshop.coffeeshopMobile',
  );
}
