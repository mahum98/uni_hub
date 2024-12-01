import 'dart:convert';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

class FCMService {
  final FlutterLocalNotificationsPlugin localNotificationsPlugin =
      FlutterLocalNotificationsPlugin();

  Future<void> sendNotificationLocally({
    required String title,
    required String body,
    required String channelId,
  }) async {
    const AndroidNotificationDetails androidDetails =
        AndroidNotificationDetails(
      'chat_notifications', // Use chat channel by default
      'Chat Notifications',
      channelDescription: 'Notifications for new chat messages.',
      importance: Importance.high,
      priority: Priority.high,
    );

    const NotificationDetails notificationDetails = NotificationDetails(
      android: androidDetails,
    );

    await localNotificationsPlugin.show(
      0, // Notification ID
      title,
      body,
      notificationDetails,
    );
  }

  Future<void> sendNotificationViaFCM(String receiverToken, String title,
      String body, Map<String, dynamic>? data) async {
    try {
      // Example FCM send logic
      final Map<String, dynamic> message = {
        'message': {
          'token': receiverToken,
          'notification': {
            'title': title,
            'body': body,
          },
          'android': {
            'notification': {
              'channel_id': 'chat_notifications',
            },
          },
          'data': data ?? {},
        },
      };

      // Send via your preferred FCM API client
      print("Notification payload: $message");
    } catch (e) {
      print('Failed to send notification: $e');
    }
  }
}
