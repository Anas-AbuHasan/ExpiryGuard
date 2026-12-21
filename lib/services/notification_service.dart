import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';

import '../core/constants.dart';
import '../l10n/strings.dart';

/// Result of trying to register this device for push notifications.
enum PushResult { enabled, denied, unsupported, failed }

/// Registers the device so the Firebase function can send it notifications.
class NotificationService {
  NotificationService({FirebaseFirestore? firestore})
    : _db = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _db;

  Future<PushResult> registerDevice(String uid) async {
    const webVapidKey = String.fromEnvironment('FCM_WEB_VAPID_KEY');
    if (kIsWeb && webVapidKey.isEmpty) return PushResult.unsupported;
    try {
      final messaging = FirebaseMessaging.instance;
      final settings = await messaging.requestPermission();
      final allowed =
          settings.authorizationStatus == AuthorizationStatus.authorized ||
          settings.authorizationStatus == AuthorizationStatus.provisional;
      if (!allowed) return PushResult.denied;

      // getToken still returns a classic FCM token that the Admin SDK can
      // target; the newer register()/onRegistered API is FID based.
      // ignore: deprecated_member_use
      final token = await messaging.getToken(
        vapidKey: kIsWeb ? webVapidKey : null,
      );
      if (token == null) return PushResult.failed;
      await _saveToken(uid, token);
      // ignore: deprecated_member_use
      messaging.onTokenRefresh.listen((t) => _saveToken(uid, t));
      return PushResult.enabled;
    } catch (_) {
      return PushResult.failed;
    }
  }

  Future<void> _saveToken(String uid, String token) =>
      _db.collection(Collections.users).doc(uid).update({
        'fcmTokens': FieldValue.arrayUnion([token]),
      });

  static String messageFor(PushResult r) => switch (r) {
    PushResult.enabled => S.pushEnabled,
    PushResult.denied => S.pushDenied,
    PushResult.unsupported => S.pushUnsupportedWeb,
    PushResult.failed => S.pushFailed,
  };
}
