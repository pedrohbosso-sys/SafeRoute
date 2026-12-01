import 'package:flutter/foundation.dart';
import 'package:firebase_core/firebase_core.dart';

const _apiKey = String.fromEnvironment(
  'FIREBASE_API_KEY',
  defaultValue: 'AIzaSyA802z4Wre53vA_xoTSG26u-cSVd2GEt1Q',
);
const _messagingSenderId = String.fromEnvironment(
  'FIREBASE_MESSAGING_SENDER_ID',
  defaultValue: '701104465374',
);
const _projectId = String.fromEnvironment(
  'FIREBASE_PROJECT_ID',
  defaultValue: 'safe-route-985bd',
);
const _storageBucket = String.fromEnvironment(
  'FIREBASE_STORAGE_BUCKET',
  defaultValue: '',
);
const _authDomain = String.fromEnvironment(
  'FIREBASE_AUTH_DOMAIN',
  defaultValue: 'safe-route-985bd.firebaseapp.com',
);
const _androidAppId = String.fromEnvironment(
  'FIREBASE_ANDROID_APP_ID',
  defaultValue: 'PUT_YOUR_FIREBASE_ANDROID_APP_ID_HERE',
);
const _iosAppId = String.fromEnvironment(
  'FIREBASE_IOS_APP_ID',
  defaultValue: 'PUT_YOUR_FIREBASE_IOS_APP_ID_HERE',
);
const _webAppId = String.fromEnvironment(
  'FIREBASE_WEB_APP_ID',
  defaultValue: '1:701104465374:web:f2df0fa4c830f3235a294f',
);
const _macosAppId = String.fromEnvironment(
  'FIREBASE_MACOS_APP_ID',
  defaultValue: 'PUT_YOUR_FIREBASE_MACOS_APP_ID_HERE',
);
const _iosBundleId = String.fromEnvironment(
  'FIREBASE_IOS_BUNDLE_ID',
  defaultValue: 'com.saferoute.saferoute',
);

bool get _hasPlaceholder =>
    _apiKey.startsWith('PUT_YOUR_') ||
    _messagingSenderId.startsWith('PUT_YOUR_') ||
    _projectId.startsWith('PUT_YOUR_');

FirebaseOptions? firebaseOptionsForCurrentPlatform() {
  final String? appId;
  final String? authDomain;
  final String? bundleId;
  if (kIsWeb) {
    appId = _webAppId;
    authDomain = _authDomain;
    bundleId = null;
  } else {
    switch (defaultTargetPlatform) {
      case TargetPlatform.android:
        appId = _androidAppId;
        authDomain = null;
        bundleId = null;
        break;
      case TargetPlatform.iOS:
        appId = _iosAppId;
        authDomain = null;
        bundleId = _iosBundleId;
        break;
      case TargetPlatform.macOS:
        appId = _macosAppId;
        authDomain = null;
        bundleId = _iosBundleId;
        break;
      case TargetPlatform.fuchsia:
      case TargetPlatform.linux:
      case TargetPlatform.windows:
        return null;
    }
  }
  if (_hasPlaceholder ||
      appId.startsWith('PUT_YOUR_') ||
      (kIsWeb && _authDomain.startsWith('PUT_YOUR_'))) {
    return null;
  }
  return FirebaseOptions(
    apiKey: _apiKey,
    appId: appId,
    messagingSenderId: _messagingSenderId,
    projectId: _projectId,
    storageBucket:
        _storageBucket.isEmpty || _storageBucket.startsWith('PUT_YOUR_')
        ? null
        : _storageBucket,
    authDomain: authDomain,
    iosBundleId: bundleId,
  );
}
 