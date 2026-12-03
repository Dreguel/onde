import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Fonctions natives : icône alternative (Android + iOS) et AirPlay (iOS).
class Native {
  static const _android = MethodChannel('onde/update');
  static const _ios = MethodChannel('onde/native');

  static bool get _isAndroid => !kIsWeb && Platform.isAndroid;
  static bool get _isIOS => !kIsWeb && Platform.isIOS;

  static bool get canSwitchIcon => _isAndroid || _isIOS;
  static bool get airPlaySupported => _isIOS;

  static MethodChannel get _ch => _isIOS ? _ios : _android;

  static Future<bool> isAltIcon() async {
    if (!canSwitchIcon) return false;
    try {
      return (await _ch.invokeMethod<bool>('getIcon')) ?? false;
    } catch (_) {
      return false;
    }
  }

  static Future<void> setAltIcon(bool alt) async {
    if (!canSwitchIcon) return;
    await _ch.invokeMethod('setIcon', {'alt': alt});
  }

  /// Ouvre le lecteur iOS natif (bouton AirPlay intégré).
  /// Renvoie la position (en secondes) quand on le ferme.
  static Future<double> playNative(String url, {required String userAgent, double start = 0}) async {
    final r = await _ios.invokeMethod<num>('playNative', {'url': url, 'userAgent': userAgent, 'start': start});
    return (r ?? 0).toDouble();
  }
}
