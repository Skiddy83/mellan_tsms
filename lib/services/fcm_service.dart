import 'dart:developer';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_messaging/firebase_messaging.dart';

/// FcmService
///
/// - Requests notification permission (where needed).
/// - Fetches the FCM token for this device.
/// - Stores the token on the current user document:
///     users/{uid}.fcmTokens = [token1, token2, ...]
/// - Listens for foreground and tap-on-notification events.
class FcmService {
  FcmService._internal();

  static final FcmService instance = FcmService._internal();

  /// Call this after login (e.g. from HomeScreen initState).
  Future<void> initForCurrentUser() async {
    log('✅ FCM initialized for current user');
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      log('FCM: No logged-in user, skipping FCM init.');
      return;
    }

    final messaging = FirebaseMessaging.instance;

    // 1. Ask for notification permission (mainly for iOS / web).
    final settings = await messaging.requestPermission(
      alert: true,
      badge: true,
      sound: true,
    );

    log('FCM: User granted permission: ${settings.authorizationStatus}');

    // 2. Get the current device token.
    final token = await messaging.getToken();
    if (token == null) {
      log('FCM: Failed to get FCM token');
    } else {
      log('FCM: Got FCM token: $token');
      await _saveTokenForUser(user.uid, token);
    }

    // 3. Handle token refresh (e.g. after reinstall).
    FirebaseMessaging.instance.onTokenRefresh.listen((newToken) async {
      log('FCM: Token refreshed: $newToken');
      await _saveTokenForUser(user.uid, newToken);
    });

    // 4. Foreground messages (app open)
    FirebaseMessaging.onMessage.listen((RemoteMessage message) {
      final title = message.notification?.title ?? 'TSMS Notification';
      final body = message.notification?.body ?? '';
      log('FCM: Foreground message received: $title - $body');

      // For now we just log. Later we can show in-app banners / dialogs.
      // If you want a quick snackbar inside HomeScreen, we can wire that next.
    });

    // 5. When user taps a notification and opens the app
    FirebaseMessaging.onMessageOpenedApp.listen((RemoteMessage message) {
      log('FCM: Notification opened app. Data: ${message.data}');

      // Here you can later navigate based on message.data['type'], e.g.:
      // - daily_banking_reminder -> open driver summary
      // - variance_alert_today   -> open admin summary
      // - missing_trips_alert    -> open driver statement
    });

    // 6. If app was launched from a terminated state by tapping a notification
    final initialMessage = await FirebaseMessaging.instance.getInitialMessage();
    if (initialMessage != null) {
      log('FCM: App opened from terminated via notification. Data: ${initialMessage.data}');
      // Same: you can navigate based on the type later if you wish.
    }
  }

  Future<void> _saveTokenForUser(String uid, String token) async {
    try {
      await FirebaseFirestore.instance.collection('users').doc(uid).set(
        {
          'fcmTokens': FieldValue.arrayUnion([token]),
        },
        SetOptions(merge: true),
      );
      log('FCM: Token saved for user $uid');
    } catch (e) {
      log('FCM: Error saving token for user $uid: $e');
    }
  }
}