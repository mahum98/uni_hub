import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:googleapis_auth/auth_io.dart';
import 'package:uni_hub/components/club.dart';
import 'package:uni_hub/components/user.dart';
import 'package:uni_hub/pages/clubs/club_management_page.dart';
import 'package:uni_hub/pages/events/event_management_page.dart';
import 'package:uni_hub/pages/tasks/manage_tasks_page.dart';

import '../components/event.dart';
import '../main.dart';
import '../pages/chats/chat_screen.dart';
import '../pages/clubs/club_profile_page.dart';
import '../pages/events/event_page.dart';
import '../pages/home/searched_profile.dart';

@pragma('vm:entry-point')
Future<void> _firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  final currentUserId = FirebaseAuth.instance.currentUser?.uid;
  final senderId = message.data['senderId'] as String?;

  // Ignore the notification if the sender is the current user
  if (currentUserId != null && senderId == currentUserId) {
    print('Ignoring notification: Sender is the current user');
    return;
  }
  await NotificationService.instance.setupFlutterNotifications();
  await NotificationService.instance.showNotification(message);
}

class NotificationService {
  NotificationService._();

  static final NotificationService instance = NotificationService._();
  final _messaging = FirebaseMessaging.instance;
  final _localNotifications = FlutterLocalNotificationsPlugin();
  bool _isFlutterLocalNotificationsInitialized = false;

  Future<void> initialize() async {
    FirebaseMessaging.onBackgroundMessage(_firebaseMessagingBackgroundHandler);
    await _requestPermission();
    await _setupMessageHandlers();
    final token = await getAccessToken();
    final user = FirebaseAuth.instance.currentUser;
    final fcmToken = await FirebaseMessaging.instance.getToken();
    if (user != null) {
      final userId = user.uid;
      await StudentUsersCollection()
          .usersCollection
          .doc(userId)
          .update({'fcmToken': fcmToken});
      print('FCM Token: $fcmToken');
    }
  }

  Future<String> getAccessToken() async {
    try {
      // Load the service account JSON
      final key =
          await rootBundle.loadString('assets/unihub-7590d-6efe92b5685b.json');

      // Create the credentials from the service account JSON
      final credentials = ServiceAccountCredentials.fromJson(key);

      // Define the required scopes for the API
      final scopes = ['https://www.googleapis.com/auth/firebase.messaging'];

      // Get the authenticated client
      final authClient = await clientViaServiceAccount(credentials, scopes);

      // Extract and return the access token
      final accessToken = authClient.credentials.accessToken;
      return accessToken.data;
    } catch (e) {
      print('Error in getAccessToken: $e');
      throw Exception('Failed to get access token: $e');
    }
  }

  // Request notification permissions
  Future<void> _requestPermission() async {
    final settings = await _messaging.requestPermission(
      alert: true,
      badge: true,
      sound: true,
      provisional: false,
      announcement: false,
      criticalAlert: false,
    );
    print('Permission status: ${settings.authorizationStatus}');
  }

  Future<void> setupFlutterNotifications() async {
    if (_isFlutterLocalNotificationsInitialized) return;
//android setup
    /*const AndroidNotificationChannel chatChannel = AndroidNotificationChannel(
      'chat_notifications',
      'Chat Notifications',
      description: 'Notifications for new chat messages.',
      importance: Importance.high,
    );
    const AndroidNotificationChannel generalChannel =
        AndroidNotificationChannel(
      'general_notifications',
      'General Notifications',
      description: 'Notifications for general app updates.',
      importance: Importance.defaultImportance,
    );

    await _localNotifications
        .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin>()
        ?.createNotificationChannel(chatChannel);

    await _localNotifications
        .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin>()
        ?.createNotificationChannel(generalChannel);

    print('Notification channels created!');*/

    const channel = AndroidNotificationChannel(
        'high_imp_channel', 'high importance notifications',
        importance: Importance.high);
    await _localNotifications
        .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin>()
        ?.createNotificationChannel(channel);
    const initializationSettingsAndroid =
        AndroidInitializationSettings('@mipmap/ic_launcher');

    //ios setup
    /* final initializationSettingsDarwin = DarwinInitializationSettings(
        onDidReceiveLocalNotification: (id, title, body, payload) async {
      //handle ios foreground notifications
    });*/
    final initializationSettings = InitializationSettings(
      android: initializationSettingsAndroid,
      //    iOS: initializationSettingsDarwin
    );
    await _localNotifications.initialize(initializationSettings,
        onDidReceiveNotificationResponse: (details) {
      //handle onTap of notification
    });
    _isFlutterLocalNotificationsInitialized = true;
  }

  Future<void> showNotification(RemoteMessage message) async {
    RemoteNotification? notification = message.notification;
    AndroidNotification? android = message.notification?.android;
    if (notification != null && android != null) {
      await _localNotifications.show(
          notification.hashCode,
          notification.title,
          notification.body,
          NotificationDetails(
              android: AndroidNotificationDetails(
                  'high_imp_channel', 'high importance notifications',
                  channelDescription: '',
                  importance: Importance.high,
                  priority: Priority.high,
                  icon: '../assets/logo.jpeg'),
              iOS: DarwinNotificationDetails(
                presentAlert: true,
                presentBadge: true,
                presentSound: true,
              )),
          payload: message.data.toString());
    }
  }

  Future<void> _setupMessageHandlers() async {
    //foreground
    FirebaseMessaging.onMessage.listen((message) {
      final currentUserId = FirebaseAuth.instance.currentUser?.uid;
      final senderId = message.data['senderId'] as String?;

      // Ignore the notification if the sender is the current user
      if (currentUserId != null && senderId == currentUserId) {
        print('Ignoring notification: Sender is the current user');
        return;
      }
      showNotification(message);
    });
    //background
    FirebaseMessaging.onMessageOpenedApp.listen(_handleBackgroundMessage);
    //opened app
    final initialMessage = await _messaging.getInitialMessage();
    if (initialMessage != null) {
      _handleBackgroundMessage(initialMessage);
    }
  }

  Future<void> _handleBackgroundMessage(RemoteMessage message) async {
    final data = message.data;

    switch (data['type']) {
      case ('friend_request'):
        {
          final String senderId = data['senderId'];
          final userRef =
              await StudentUsersCollection().usersCollection.doc(senderId);
          final user = StudentUser.fromFirestore(
              userRef as Map<String, dynamic>, userRef.id);
          navigatorKey.currentState?.push(
            MaterialPageRoute(
              builder: (context) => SearchedProfile(user: user),
            ),
          );
        }
        break;
      case ('text_message'):
        {
          final String otherUsername =
              await StudentUsersCollection().getUsername(data['senderId']);
          navigatorKey.currentState?.push(
            MaterialPageRoute(
              builder: (context) => ChatScreen(
                chatId: data['chatId'],
                otherUsername: otherUsername,
                otherUserId: data['senderId'],
              ),
            ),
          );
        }
        break;
      case ('task_assignment'):
        {
          navigatorKey.currentState?.push(
            MaterialPageRoute(
              builder: (context) => ManageTasksPage(
                clubId: data['clubId'],
                eventId: data['eventId'],
                isAdmin: data['isAdmin'] ?? false,
              ),
            ),
          );
        }
        break;
      case ('task_completion'):
        {
          navigatorKey.currentState?.push(
            MaterialPageRoute(
              builder: (context) => ManageTasksPage(
                clubId: data['clubId'],
                eventId: data['eventId'],
                isAdmin: data['isAdmin'] ?? true,
              ),
            ),
          );
        }
        break;
      case ('event'):
        {
          navigatorKey.currentState?.push(
            MaterialPageRoute(
              builder: (context) => EventDetailsPage(eventId: data['eventId']),
            ),
          );
        }
        break;
      case ('join_request'):
        {
          navigatorKey.currentState?.push(
            MaterialPageRoute(
              builder: (context) => ClubManagementPage(clubId: data['clubId']),
            ),
          );
        }
        break;
      case ('club_announcement'):
        {
          final clubId = data['clubId'];
          final clubData = await ClubsCollection().getClubData(clubId);
          final club = Club.fromFirestore(clubData!, clubId);
          navigatorKey.currentState?.push(
            MaterialPageRoute(
              builder: (context) => ClubProfilePage(club: club),
            ),
          );
        }
        break;
      case ('event_update'):
        {
          final event = await EventCollection().getEventById(data['eventId']);
          navigatorKey.currentState?.push(
            MaterialPageRoute(
              builder: (context) => EventPage(
                event: event!,
                isAdmin: event.postedBy
                        .compareTo(FirebaseAuth.instance.currentUser!.uid) ==
                    0,
              ),
            ),
          );
        }
        break;
      case ('  '):
        {}
        break;
    }
  }
}
