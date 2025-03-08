import 'dart:async';
import 'package:app_links/app_links.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_app_check/firebase_app_check.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:uni_hub/pages/events/event_page_loader.dart';
import 'package:uni_hub/themes/theme_data.dart';
import 'authentication/start_page.dart';
import 'package:fluttertoast/fluttertoast.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

final FlutterLocalNotificationsPlugin flutterLocalNotificationsPlugin =
    FlutterLocalNotificationsPlugin();

void setupNotificationChannels() async {
  const AndroidNotificationChannel chatChannel = AndroidNotificationChannel(
    'chat_notifications',
    'Chat Notifications',
    description: 'Notifications for new chat messages.',
    importance: Importance.high,
  );

  const AndroidNotificationChannel generalChannel = AndroidNotificationChannel(
    'general_notifications',
    'General Notifications',
    description: 'Notifications for general app updates.',
    importance: Importance.defaultImportance,
  );

  await flutterLocalNotificationsPlugin
      .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>()
      ?.createNotificationChannel(chatChannel);

  await flutterLocalNotificationsPlugin
      .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>()
      ?.createNotificationChannel(generalChannel);

  print('Notification channels created!');
}

void checkConnectivity() {
  Connectivity().onConnectivityChanged.listen((result) {
    if (result == ConnectivityResult.none) {
      Fluttertoast.showToast(msg: 'No internet connection!');
    } else {
      Fluttertoast.showToast(msg: 'Internet connection restored!');
    }
  });
}
Future<void> addAttendedFieldToRegisteredUsers() async {
  try {
    // Get all events
    final eventsSnapshot =
    await FirebaseFirestore.instance.collection('events').get();

    // Iterate through each event
    for (var eventDoc in eventsSnapshot.docs) {
      final eventId = eventDoc.id;

      // Get all registered users for this event
      final registeredUsersSnapshot = await FirebaseFirestore.instance
          .collection('events')
          .doc(eventId)
          .collection('registeredUsers')
          .get();

      // Update each registered user document
      for (var userDoc in registeredUsersSnapshot.docs) {
        final userData = userDoc.data();
        // Check if 'attended' field is missing
        if (!userData.containsKey('attended')) {
          await FirebaseFirestore.instance
              .collection('events')
              .doc(eventId)
              .collection('registeredUsers')
              .doc(userDoc.id)
              .update({
            'attended': false, // Add attended field with default false
            // Optionally add attendedAt as null if you plan to use it
            'attendedAt': null,
          });
          print('Updated registered user ${userDoc.id} in event $eventId');
        }
      }
    }
    print('Successfully added attended field to all registered users!');
  } catch (e) {
    print('Error adding attended field: $e');
  }
}

final GlobalKey<NavigatorState> navigatorKey = GlobalKey<NavigatorState>();

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp();
  addAttendedFieldToRegisteredUsers();
  //await NotificationService.instance.initialize();
  await dotenv.load(fileName: ".env");
  await FirebaseAppCheck.instance.activate(
    androidProvider: AndroidProvider.debug,
  );
  //checkConnectivity();
  //await migrateGoogleFormLinkToLink();

  runApp(MyApp());
}

class MyApp extends StatefulWidget {
  MyApp({super.key});

  @override
  State<MyApp> createState() => _MyAppState();
}

class _MyAppState extends State<MyApp> {
  final AppLinks _appLinks = AppLinks();

  @override
  void initState() {
    super.initState();
    _initDeepLinks();
  }

  Future<void> _initDeepLinks() async {
    // Handle initial deep link (app opened via link)
    final initialUri = await _appLinks.getInitialLink();
    if (initialUri != null) {
      _handleDeepLink(initialUri);
    }

    // Listen for deep links while app is running
    _appLinks.uriLinkStream.listen(_handleDeepLink, onError: (err) {
      debugPrint('Error handling deep link: $err');
    });
  }

  void _handleDeepLink(Uri uri) {
    if (uri.scheme == 'unihub' && uri.host == 'event') {
      final eventId = uri.pathSegments.isNotEmpty ? uri.pathSegments.last : null;
      if (eventId != null && navigatorKey.currentState != null) {
        navigatorKey.currentState!.push(
          MaterialPageRoute(
            builder: (context) => EventPageLoader(eventId: eventId),
          ),
        );
      }
    }
  }
  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      // For normal date format
      supportedLocales: const [
        Locale('en', 'GB'),
        Locale('en', 'US'),
        Locale('en', 'IN'),
      ],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ],
      localeResolutionCallback: (locale, supportedLocales) {
        for (var supportedLocale in supportedLocales) {
          if (supportedLocale.languageCode == locale?.languageCode &&
              supportedLocale.countryCode == locale?.countryCode) {
            return supportedLocale;
          }
        }
        return supportedLocales.first;
      },
      locale: const Locale('en', 'IN'),
      navigatorKey: navigatorKey,
      debugShowCheckedModeBanner: false,
      title: 'University Hub',
      theme: lightMode,
      darkTheme: darkMode,
      themeMode: ThemeMode.system,
      initialRoute: '/',
      routes: {
        '/': (context) => StartPage(),
      },
      onGenerateRoute: (settings) {
        if (settings.name?.startsWith('/event') ?? false) {
          final uri = Uri.parse(settings.name!);
          final eventId = uri.pathSegments.last;
          return MaterialPageRoute(
            builder: (context) => EventPageLoader(eventId: eventId),
          );
        }
        return null; // Let routes handle other cases
      },
      onGenerateInitialRoutes: (initialRoute) {
        // No need for DeepLinkHandler; handled by _initDeepLinks
        return [MaterialPageRoute(builder: (_) => StartPage())];
      },
    );
  }
}
