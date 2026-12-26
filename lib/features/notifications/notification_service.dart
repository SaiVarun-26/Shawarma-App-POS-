import 'dart:developer' as developer;

import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../auth/domain/app_user.dart';
import '../staff/domain/staff_repository.dart';

/// New-order alerts for the kitchen and FCM device registration.
///
/// The kitchen screen hears new orders through a Firestore listener and calls
/// [alertNewOrder] for an immediate local sound and vibration. FCM is prepared
/// for server-sent push messages (topic "kitchen") when Firebase is configured.
class NotificationService {
  NotificationService(this._prefs, {required this.firebaseEnabled});

  final SharedPreferences _prefs;
  final bool firebaseEnabled;

  static const String _soundKey = 'device_sound_enabled';
  static const String _vibrationKey = 'device_vibration_enabled';
  bool _fcmBound = false;

  bool get soundEnabled => _prefs.getBool(_soundKey) ?? true;

  bool get vibrationEnabled => _prefs.getBool(_vibrationKey) ?? false;

  Future<void> setSoundEnabled(bool value) => _prefs.setBool(_soundKey, value);

  Future<void> setVibrationEnabled(bool value) =>
      _prefs.setBool(_vibrationKey, value);

  /// Requests notification permission and registers the device for the role.
  Future<void> onSignedIn(AppUser user, StaffRepository staff) async {
    if (!firebaseEnabled) return;
    try {
      final messaging = FirebaseMessaging.instance;
      await messaging.requestPermission(alert: true, badge: false, sound: true);
      if (!kIsWeb) {
        await messaging.register();
        final token = await messaging.onRegistered.first.timeout(
          const Duration(seconds: 8),
          onTimeout: () => '',
        );
        if (token.isNotEmpty) {
          await staff.updateFcmToken(user.uid, token);
        }
      }
      if (user.isChef) {
        await messaging.subscribeToTopic('kitchen');
      } else {
        await messaging.unsubscribeFromTopic('kitchen');
      }
      if (!_fcmBound) {
        _fcmBound = true;
        FirebaseMessaging.onMessage.listen((message) {
          if (message.data['type'] == 'new_order') {
            alertNewOrder();
          }
        });
      }
    } catch (error) {
      developer.log('FCM setup skipped: $error', name: 'notifications');
    }
  }

  /// Small alert for a new kitchen order. Never flashes the screen.
  Future<void> alertNewOrder() async {
    if (soundEnabled) {
      await SystemSound.play(SystemSoundType.alert);
    }
    if (vibrationEnabled) {
      await HapticFeedback.mediumImpact();
    }
  }
}
