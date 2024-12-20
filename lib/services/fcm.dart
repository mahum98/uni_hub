import 'dart:convert';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'dart:io';
import 'package:googleapis_auth/auth_io.dart';
import 'package:http/http.dart' as http;
import 'package:flutter/services.dart';

class FCMService {
/*
  Future<void> sendNotification(String token) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      print('User not signed in.');
      return;
    }

    final idToken = await user.getIdToken();

    final url = Uri.parse('https://fcm.googleapis.com/fcm/send');
    final headers = {
      'Authorization': 'Bearer: $idToken',
      'Content-Type': 'application/json',
    };
    final body = jsonEncode({
      'to': token,
      'notification': {
        'title': 'Notification Title',
        'body': 'Notification Body',
      },
    });

    final response = await http.post(url, headers: headers, body: body);

    if (response.statusCode == 200) {
      print('Notification sent successfully!');
    } else {
      print('Error sending notification: ${response.statusCode}');
      print('Error message: ${response.body}');
    }
  }
*/

/*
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
*/

  Future<String> loadPrivateKey() async {
    return await rootBundle.loadString(
        'assets/unihub-7590d-firebase-adminsdk-8zx9v-e58ece2960.json');
  }

  // Add your server key here from Firebase Console -> Project Settings -> Cloud Messaging
  Future<void> sendNotificationViaFCM(String receiverToken, String title,
      String body, Map<String, dynamic>? data) async {
    const String fcmUrl =
        'https://fcm.googleapis.com/v1/projects/unihub-7590d/messages:send';

    try {
      // Load the private key JSON file
      final credentials =
          ServiceAccountCredentials.fromJson(await loadPrivateKey());

      // Authenticate and get access credentials
      final authClient = await clientViaServiceAccount(
        credentials,
        [
          'https://www.googleapis.com/auth/cloud-messaging',
          'https://www.googleapis.com/auth/firebase.messaging'
        ],
      );

      // Construct the FCM message payload
      final Map<String, dynamic> payload = {
        'message': {
          'token': receiverToken,
          'notification': {
            'title': title,
            'body': body,
          },
          'android': {
            'notification': {
              'channel_id': 'high_imp_channel',
            },
          },
          'data': data ?? {},
        },
      };
      final user = FirebaseAuth.instance.currentUser;
      final idToken = await user?.getIdToken();

      // Send the FCM notification
      final response = await authClient.post(
        Uri.parse(fcmUrl),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode(payload),
      );

      // Handle response
      if (response.statusCode == 200) {
        print('Notification sent successfully: ${response.body}');
      } else {
        print(
            'Failed to send notification: ${response.statusCode} ${response.body}');
      }
    } catch (e) {
      print('Error sending notification: $e');
    }
  }
}
