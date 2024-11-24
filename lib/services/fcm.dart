import 'dart:convert';
import 'package:http/http.dart' as http;

class FCMService {
  static const String serverKey =
      'YOUR_SERVER_KEY'; // Get this from Firebase Console > Project Settings > Cloud Messaging > Server Key

  // Send a notification
  static Future<void> sendNotification({
    required String receiverToken,
    required String title,
    required String body,
    Map<String, dynamic>? data,
  }) async {
    try {
      final url = Uri.parse('https://fcm.googleapis.com/fcm/send');
      final response = await http.post(
        url,
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'key=$serverKey',
        },
        body: jsonEncode({
          'to': receiverToken,
          'notification': {
            'title': title,
            'body': body,
          },
          'data': data ?? {}, // Optional custom data
        }),
      );

      if (response.statusCode == 200) {
        print('Notification sent successfully!');
      } else {
        print('Failed to send notification: ${response.body}');
      }
    } catch (e) {
      print('Error sending notification: $e');
    }
  }
}
