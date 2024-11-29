import 'dart:convert';
//import 'dart:io';
//import 'package:http/http.dart' as http;
import 'package:flutter/services.dart';
import 'package:googleapis_auth/auth_io.dart';

class FCMService {
  final Future<String> serviceAccountJson = loadPrivateKey();

  static Future<String> loadPrivateKey() async {
    try {
      const String assetPath = 'assets/private_key.json';
      // Load the JSON file from the assets
      final String keyData = await rootBundle.loadString(assetPath);
      final parsedKey = jsonDecode(keyData); // Throws error if invalid JSON
      if (parsedKey == null || parsedKey.isEmpty) {
        throw FormatException('Private key JSON is empty or invalid.');
      }
      return keyData;
    } catch (e) {
      print('Error loading private key: $e');
      return '';
    }
  }

  Future<void> sendNotification(String receiverToken, String title, String body,
      Map<String, dynamic>? data) async {
    try {
      final accountCredentials =
          ServiceAccountCredentials.fromJson(serviceAccountJson);
      final client = await clientViaServiceAccount(
        accountCredentials,
        ['https://www.googleapis.com/auth/firebase.messaging'],
      );
      final url = Uri.parse(
          'https://fcm.googleapis.com/v1/projects/unihub-7590d/messages:send');
      final message = {
        'message': {
          'token': receiverToken,
          'notification': {
            'title': title,
            'body': body,
          },
          'data': data ?? {},
        },
      };

      final response = await client.post(
        url,
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode(message),
      );

      if (response.statusCode == 200) {
        print('Notification sent!');
      } else {
        print('Error sending notification: ${response.body}');
      }
    } catch (e) {
      print('Failed to send notification: $e');
    }
  }
}
