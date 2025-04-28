import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/services.dart';
import 'package:googleapis_auth/auth_io.dart';
import 'package:http/http.dart' as http;

import '../components/user.dart';

class FCMService {
  /// onetime run method to update subs of all current users
  Future<void> subscribeAllUsersToClubTopics() async {
    try {
      // Step 1: Fetch all clubs
      final clubsSnapshot =
          await FirebaseFirestore.instance.collection('clubs').get();

      // Step 2: Process each club
      for (var clubDoc in clubsSnapshot.docs) {
        final clubData = clubDoc.data();
        final chatId = clubDoc.id;
/*
        if (chatId == null) {
          print('Skipping club ${clubDoc.id}: No chatId');
          continue;
        }
*/
        // Step 3: Fetch members from the clubMembers subcollection
        final membersSnapshot = await FirebaseFirestore.instance
            .collection('clubs')
            .doc(clubDoc.id)
            .collection('clubMembers')
            .get();
        final memberIds = membersSnapshot.docs.map((doc) => doc.id).toList();

        if (memberIds.isEmpty) {
          print('Skipping club ${clubDoc.id}: No members');
          continue;
        }

        // Step 4: Fetch FCM tokens for all members
        final tokenFutures = memberIds.map((userId) async {
          final token = await StudentUsersCollection().getFcmToken(userId);
          return {'userId': userId, 'token': token};
        }).toList();

        final tokenResults = await Future.wait(tokenFutures);
        final validTokens = tokenResults
            .where((result) =>
                result['token'] != null && result['token']!.isNotEmpty)
            .map((result) => result['token'] as String)
            .toList();

        // Step 5: Subscribe valid tokens to the topic (chatId)
        if (validTokens.isNotEmpty) {
          await FCMService().subscribeToTopic(validTokens, chatId);
          print('Subscribed ${validTokens.length} members to topic $chatId');
        } else {
          print('No valid tokens found for topic $chatId');
        }
      }

      print('Completed subscribing all users to their club topics.');
    } catch (e) {
      print('Error subscribing users to club topics: $e');
    }
  }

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
    return await rootBundle.loadString('assets/unihub-7590d-6efe92b5685b.json');
  }

  /// Helper method to get OAuth 2.0 token
  Future<String> _getAccessToken() async {
    final credentials =
        ServiceAccountCredentials.fromJson(await loadPrivateKey());
    final authClient = await clientViaServiceAccount(
      credentials,
      ['https://www.googleapis.com/auth/firebase.messaging'],
    );
    final accessToken = authClient.credentials.accessToken.data;
    authClient.close();
    return accessToken;
  }

  /// Send a notification to a topic
  Future<void> sendNotificationToTopic(
    String topic,

    /// notification title
    String title,

    /// notification message
    String body,

    /// payload
    Map<String, dynamic>? data,
  ) async {
    const String fcmUrl =
        'https://fcm.googleapis.com/v1/projects/unihub-7590d/messages:send';
    final accessToken = await _getAccessToken();

    try {
      final Map<String, dynamic> payload = {
        'message': {
          'topic': topic,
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

      final response = await http.post(
        Uri.parse(fcmUrl),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $accessToken',
        },
        body: jsonEncode(payload),
      );

      if (response.statusCode == 200) {
        print(
            'Notification sent to topic $topic successfully: ${response.body}');
      } else {
        print(
            'Failed to send notification to topic $topic: ${response.statusCode} ${response.body}');
      }
    } catch (e) {
      print('Error sending notification to topic $topic: $e');
    }
  }

// Subscribe tokens to a topic
  Future<void> subscribeToTopic(List<String> tokens, String topic) async {
    if (tokens.isEmpty) return;
    final accessToken = await _getAccessToken();
    try {
      final response = await http.post(
        Uri.parse(
            'https://fcm.googleapis.com/v1/projects/unihub-7590d/messages:send'),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $accessToken',
        },
        body: jsonEncode({
          'message': {
            'topic': topic,
            'notification': {
              'title': 'Subscribed to $topic',
              'body': 'You have been subscribed to $topic',
            },
            'registration_tokens': tokens,
          },
        }),
      );
      if (response.statusCode == 200) {
        print(
            'Successfully subscribed ${tokens.length} tokens to topic $topic');
      } else {
        throw Exception('Failed to subscribe: ${response.body}');
      }
    } catch (e) {
      throw Exception('Error subscribing to topic: $e');
    }
  }

// Unsubscribe tokens from a topic
  Future<void> unsubscribeFromTopic(List<String> tokens, String topic) async {
    if (tokens.isEmpty) return;
    final accessToken = await _getAccessToken();
    try {
      final response = await http.post(
        Uri.parse(
            'https://fcm.googleapis.com/v1/projects/unihub-7590d/messages:send'),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $accessToken',
        },
        body: jsonEncode({
          'message': {
            'topic': topic,
            'notification': {
              'title': 'Unsubscribed from $topic',
              'body': 'You have been unsubscribed from $topic',
            },
            'registration_tokens': tokens,
            'remove': true, // Indicates unsubscription
          },
        }),
      );
      if (response.statusCode == 200) {
        print(
            'Successfully unsubscribed ${tokens.length} tokens from topic $topic');
      } else {
        throw Exception('Failed to unsubscribe: ${response.body}');
      }
    } catch (e) {
      throw Exception('Error unsubscribing from topic: $e');
    }
  }

/*
  // Send a notification to a topic
  Future<void> sendNotificationToTopic(
    String topic,
    String title,
    String body,
    Map<String, dynamic>? data,
  ) async {
    const String fcmUrl =
        'https://fcm.googleapis.com/v1/projects/unihub-7590d/messages:send';
    AuthClient? authClient;

    try {
      final credentials =
          ServiceAccountCredentials.fromJson(await loadPrivateKey());
      authClient = await clientViaServiceAccount(
        credentials,
        ['https://www.googleapis.com/auth/firebase.messaging'],
      );

      final Map<String, dynamic> payload = {
        'message': {
          'topic': topic,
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

      final response = await authClient.post(
        Uri.parse(fcmUrl),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer ${authClient.credentials.accessToken.data}',
        },
        body: jsonEncode(payload),
      );

      if (response.statusCode == 200) {
        print(
            'Notification sent to topic $topic successfully: ${response.body}');
      } else {
        print(
            'Failed to send notification to topic $topic: ${response.statusCode} ${response.body}');
      }
    } catch (e) {
      print('Error sending notification to topic $topic: $e');
    } finally {
      authClient?.close();
    }
  }

  // Subscribe tokens to a topic
  Future<void> subscribeToTopic(List<String> tokens, String topic) async {
    const String fcmUrl =
        'https://fcm.googleapis.com/v1/projects/unihub-7590d/messages:send';
    AuthClient? authClient;

    try {
      final credentials =
          ServiceAccountCredentials.fromJson(await loadPrivateKey());
      authClient = await clientViaServiceAccount(
        credentials,
        ['https://www.googleapis.com/auth/firebase.messaging'],
      );

      // Use Instance ID API to subscribe tokens to a topic
      final response = await authClient.post(
        Uri.parse('https://iid.googleapis.com/iid/v1:batchAdd'),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer ${authClient.credentials.accessToken.data}',
        },
        body: jsonEncode({
          'to': '/topics/$topic',
          'registration_tokens': tokens,
        }),
      );

      if (response.statusCode == 200) {
        print(
            'Successfully subscribed ${tokens.length} tokens to topic $topic');
      } else {
        print(
            'Failed to subscribe to topic $topic: ${response.statusCode} ${response.body}');
      }
    } catch (e) {
      print('Error subscribing to topic $topic: $e');
    } finally {
      authClient?.close();
    }
  }

  // Unsubscribe tokens from a topic
  Future<void> unsubscribeFromTopic(List<String> tokens, String topic) async {
    const String fcmUrl =
        'https://fcm.googleapis.com/v1/projects/unihub-7590d/messages:send';
    AuthClient? authClient;

    try {
      final credentials =
          ServiceAccountCredentials.fromJson(await loadPrivateKey());
      authClient = await clientViaServiceAccount(
        credentials,
        ['https://www.googleapis.com/auth/firebase.messaging'],
      );

      // Use Instance ID API to unsubscribe tokens from a topic
      final response = await authClient.post(
        Uri.parse('https://iid.googleapis.com/iid/v1:batchRemove'),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer ${authClient.credentials.accessToken.data}',
        },
        body: jsonEncode({
          'to': '/topics/$topic',
          'registration_tokens': tokens,
        }),
      );

      if (response.statusCode == 200) {
        print(
            'Successfully unsubscribed ${tokens.length} tokens from topic $topic');
      } else {
        print(
            'Failed to unsubscribe from topic $topic: ${response.statusCode} ${response.body}');
      }
    } catch (e) {
      print('Error unsubscribing from topic $topic: $e');
    } finally {
      authClient?.close();
    }
  }
*/

  /*Future<void> sendMulticastNotificationViaFCM(
    List<String> receiverTokens,
    // List of FCM tokens for multiple users
    String title,
    String body,
    Map<String, dynamic>? data,
  ) async {
    const String fcmUrl =
        'https://fcm.googleapis.com/v1/projects/unihub-7590d/messages:send';
    AuthClient? authClient;
    try {
      // Load the private key JSON file
      final credentials =
          ServiceAccountCredentials.fromJson(await loadPrivateKey());

      // Authenticate and get access credentials
      authClient = await clientViaServiceAccount(
        credentials,
        ['https://www.googleapis.com/auth/firebase.messaging'],
      );

      // Batch tokens into groups of 500 (FCM limit for multicast)
      const int batchSize = 500;
      for (int i = 0; i < receiverTokens.length; i += batchSize) {
        final batchTokens = receiverTokens.sublist(
          i,
          i + batchSize > receiverTokens.length
              ? receiverTokens.length
              : i + batchSize,
        );

        // Construct the FCM multicast message payload
        final Map<String, dynamic> payload = {
          'message': {
            'tokens': batchTokens, // Array of tokens for multicast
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

        // Send the FCM notification
        final response = await authClient.post(
          Uri.parse(fcmUrl),
          headers: {
            'Content-Type': 'application/json',
            'Authorization':
                'Bearer ${authClient.credentials.accessToken.data}',
          },
          body: jsonEncode(payload),
        );

        // Handle response
        if (response.statusCode == 200) {
          final responseBody = jsonDecode(response.body);
          print('Multicast notification sent successfully: $responseBody');
          // Check for individual failures in the batch
          if (responseBody['failureCount'] > 0) {
            print('Some notifications failed: ${responseBody['results']}');
          }
        } else {
          print(
              'Failed to send multicast notification: ${response.statusCode} ${response.body}');
        }
      }
    } catch (e) {
      print('Error sending multicast notification: $e');
      if (e is http.ClientException) {
        print('HTTP error: ${e.message}');
      } else {
        print('Unexpected error: $e');
      }
    } finally {
      authClient?.close(); // Ensure the client is closed to free resources
    }
  }
*/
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
        ['https://www.googleapis.com/auth/firebase.messaging'],
      );

      // Print the access token for debugging
      print('Access Token: ${authClient.credentials.accessToken.data}');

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

      // Send the FCM notification
      final response = await authClient.post(
        Uri.parse(fcmUrl),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer ${authClient.credentials.accessToken.data}',
        },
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
      if (e is http.ClientException) {
        print('HTTP error: ${e.message}');
      }
      /*else if (e is AuthException) {
        print('Authentication error: ${e.message}');
      }*/
      else {
        print('Unexpected error: $e');
      }
    }
  }
}
