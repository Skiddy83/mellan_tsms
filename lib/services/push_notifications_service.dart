import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

@Deprecated('Merged into FcmService. Kept temporarily for reference; will be removed later.')
class PushNotificationsService {
  PushNotificationsService._();

  static final PushNotificationsService instance =
  PushNotificationsService._();

  final FirebaseMessaging _messaging = FirebaseMessaging.instance;

  bool _initialized = false;

  Future<void> init(BuildContext context) async {
    if (_initialized) return;
    _initialized = true;

    // 1) Ask permission (mostly iOS / Web)
    await _requestPermission();

    // 2) Get FCM token and save to Firestore under current user
    await _saveTokenToUserDoc();

    // 3) Set foreground message handler
    FirebaseMessaging.onMessage.listen((RemoteMessage message) {
      _handleForegroundMessage(context, message);
    });

    // Optional: handle when app is opened from background / terminated
    FirebaseMessaging.onMessageOpenedApp.listen((RemoteMessage message) {
      // You can navigate to specific screens based on message.data here
    });
  }

  Future<void> _requestPermission() async {
    if (kIsWeb) {
      // Web permission request
      await _messaging.requestPermission();
      return;
    }

    // On Android 13+, FCM also uses this permission model
    NotificationSettings settings = await _messaging.requestPermission(
      alert: true,
      badge: true,
      sound: true,
    );

    debugPrint('User granted permission: ${settings.authorizationStatus}');
  }

  Future<void> _saveTokenToUserDoc() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;

    try {
      final token = await _messaging.getToken();
      if (token == null) return;

      final usersRef = FirebaseFirestore.instance.collection('users');

      await usersRef.doc(user.uid).set(
        {
          'fcmTokens': FieldValue.arrayUnion([token]),
        },
        SetOptions(merge: true),
      );

      debugPrint('Saved FCM token for user ${user.uid}: $token');
    } catch (e) {
      debugPrint('Error saving FCM token: $e');
    }
  }

  void _handleForegroundMessage(
      BuildContext context, RemoteMessage message) {
    final notification = message.notification;
    if (notification == null) {
      // Data-only message; you can parse message.data if you want
      return;
    }

    final title = notification.title ?? 'Notification';
    final body = notification.body ?? '';

    // Simple in-app banner using SnackBar
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('$title\n$body'),
        duration: const Duration(seconds: 4),
      ),
    );
  }
}