// ignore_for_file: deprecated_member_use
import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../l10n/strings.dart';

enum PushResult { enabled, denied, unsupported, failed }

const _firebaseVapidKey = String.fromEnvironment(
  'FIREBASE_VAPID_KEY',
  defaultValue:
      'BGlZi4EVNZ_p3uP_NzVpEGEUitKiCqqPTZ-wrx6m_kyM3F5QKQm5HBcui_ovQLUKQVbLeuvEsQuCyYhSb9ClYPk',
);

class AppNotification {
  const AppNotification({
    required this.id,
    required this.title,
    required this.body,
    required this.type,
    required this.entityType,
    this.entityId,
    required this.createdAt,
    this.readAt,
  });

  final String id;
  final String title;
  final String body;
  final String type;
  final String entityType;
  final String? entityId;
  final DateTime createdAt;
  final DateTime? readAt;
  bool get isRead => readAt != null;

  factory AppNotification.fromMap(Map<String, dynamic> map) =>
      AppNotification(
        id: map['id'] as String,
        title: map['title'] as String,
        body: map['body'] as String,
        type: map['type'] as String,
        entityType: map['entity_type'] as String,
        entityId: map['entity_id'] as String?,
        createdAt: DateTime.parse(map['created_at'] as String),
        readAt: map['read_at'] == null
            ? null
            : DateTime.tryParse(map['read_at'] as String),
      );
}

class NotificationService extends ChangeNotifier {
  NotificationService({SupabaseClient? client})
      : _client = client ?? Supabase.instance.client {
    _authSub = _client.auth.onAuthStateChange.listen((event) {
      _restart(event.session?.user.id);
    });
    _restart(_client.auth.currentUser?.id);
  }

  final SupabaseClient _client;
  final FlutterLocalNotificationsPlugin _local =
      FlutterLocalNotificationsPlugin();
  StreamSubscription<AuthState>? _authSub;
  StreamSubscription<List<AppNotification>>? _notificationSub;
  String? _uid;
  List<AppNotification> _notifications = [];
  final Set<String> _shownNotificationIds = {};
  bool _initialized = false;

  List<AppNotification> get notifications => List.unmodifiable(_notifications);
  int get unreadCount =>
      _notifications.where((notification) => !notification.isRead).length;

  void _restart(String? uid) {
    _notificationSub?.cancel();
    _uid = uid;
    _notifications = [];
    notifyListeners();
    if (uid == null) return;
    unawaited(_syncExpiryNotifications());
    unawaited(_storeDeviceRegistration(uid));
    _notificationSub = _client
        .from('notifications')
        .stream(primaryKey: ['id'])
        .eq('user_id', uid)
        .order('created_at', ascending: false)
        .map((rows) => rows.map(AppNotification.fromMap).toList())
        .listen((rows) {
          _notifications = rows;
          notifyListeners();
          _showNewLocalNotifications(rows);
        });
  }

  Future<void> _syncExpiryNotifications() async {
    try {
        await _client.rpc('generate_expiry_notifications');
    } catch (_) {
        // Realtime and later app launches retry expiry notification generation.
    }
  }

  Future<void> _storeDeviceRegistration(String uid) async {
    try {
      final messaging = FirebaseMessaging.instance;
      final settings = await messaging.requestPermission();
      if (settings.authorizationStatus == AuthorizationStatus.denied ||
          settings.authorizationStatus == AuthorizationStatus.notDetermined) {
        return;
      }
      final token = await messaging.getToken(
        vapidKey: kIsWeb && _firebaseVapidKey.isNotEmpty
            ? _firebaseVapidKey
            : null,
      );
      if (token == null || token.isEmpty) return;
      await _savePushToken(uid, token);
      messaging.onTokenRefresh.listen((newToken) async {
        await _savePushToken(uid, newToken);
      });
    } catch (_) {}
  }

  Future<void> _savePushToken(String uid, String token) async {
    final platform = kIsWeb
        ? 'web'
        : defaultTargetPlatform == TargetPlatform.iOS
        ? 'ios'
        : 'android';
    await _client.from('notification_delivery_tokens').upsert({
      'user_id': uid,
      'platform': platform,
      'token': token,
    }, onConflict: 'user_id,platform,token');
  }

  Future<void> _ensureLocalNotifications() async {
    if (_initialized) return;
    if (kIsWeb) return;
    const android = AndroidInitializationSettings('ic_stat_expiryguard');
    const settings = InitializationSettings(android: android);
    await _local.initialize(settings);
    _initialized = true;
  }

  Future<void> _showNewLocalNotifications(
    List<AppNotification> rows,
  ) async {
    if (kIsWeb) return;
    await _ensureLocalNotifications();
    for (final notification
        in rows.where((item) => !item.isRead).take(3)) {
      if (_shownNotificationIds.contains(notification.id)) continue;
      _shownNotificationIds.add(notification.id);
      await _local.show(
        notification.id.hashCode,
        notification.title,
        notification.body,
        const NotificationDetails(
          android: AndroidNotificationDetails(
            'expiryguard_notifications',
            'ExpiryGuard Notifications',
            channelDescription: 'ExpiryGuard product and household alerts',
            icon: 'ic_stat_expiryguard',
            importance: Importance.high,
            priority: Priority.high,
          ),
        ),
      );
    }
  }

  Future<void> markRead(String notificationId) async {
    await _client
        .from('notifications')
        .update({'read_at': DateTime.now().toIso8601String()})
        .eq('id', notificationId);
  }

  Future<void> markAllRead() async {
    if (_uid == null) return;
    await _client
        .from('notifications')
        .update({'read_at': DateTime.now().toIso8601String()})
        .eq('user_id', _uid!)
        .isFilter('read_at', null);
  }

  Future<PushResult> registerDevice(String uid) async {
    try {
      final messaging = FirebaseMessaging.instance;
      final settings = await messaging.requestPermission();
      if (settings.authorizationStatus == AuthorizationStatus.denied ||
          settings.authorizationStatus == AuthorizationStatus.notDetermined) {
        return PushResult.denied;
      }

      if (!kIsWeb) {
        await _ensureLocalNotifications();
      }
      final token = await messaging.getToken(
        vapidKey: kIsWeb && _firebaseVapidKey.isNotEmpty
            ? _firebaseVapidKey
            : null,
      );
      if (token == null || token.isEmpty) return PushResult.failed;
      await _savePushToken(uid, token);
      messaging.onTokenRefresh.listen((newToken) async {
        await _savePushToken(uid, newToken);
      });
      return PushResult.enabled;
    } catch (_) {
      return PushResult.failed;
    }
  }

  static String messageFor(PushResult result) => switch (result) {
        PushResult.enabled => S.pushEnabled,
        PushResult.denied => S.pushDenied,
        PushResult.unsupported => S.pushUnsupportedWeb,
        PushResult.failed => S.pushFailed,
      };

  @override
  void dispose() {
    _authSub?.cancel();
    _notificationSub?.cancel();
    super.dispose();
  }
}
