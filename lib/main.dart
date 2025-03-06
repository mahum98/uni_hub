import 'dart:async'; //import for Timer
import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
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

final GlobalKey<NavigatorState> navigatorKey = GlobalKey<NavigatorState>();

// Future<void> migrateGoogleFormLinkToLink() async {
//   final eventsRef = FirebaseFirestore.instance.collection('events');
//   final querySnapshot = await eventsRef.get();
//
//   for (var doc in querySnapshot.docs) {
//     final data = doc.data() as Map<String, dynamic>;
//     if (data.containsKey('googleFormLink')) {
//       // Update the document with the new key 'link'
//       await eventsRef.doc(doc.id).update({
//         'link': data['googleFormLink'], // Copy the value to 'link'
//         'googleFormLink': FieldValue.delete(), // Remove old field
//       });
//     }
//   }
//   print('Migration completed!');
// }

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp();
  //await NotificationService.instance.initialize();
  await dotenv.load(fileName: ".env");
  //checkConnectivity();
  //await migrateGoogleFormLinkToLink();

  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      // for normal date format *eye roll*
      supportedLocales: [
        Locale('en', 'GB'),
        Locale('en', 'US'),
        Locale('en', 'PK')
      ],
      localizationsDelegates: [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ],
      localeResolutionCallback: (locale, supportedLocales) {
        for (var supportedLocaleLanguage in supportedLocales) {
          if (supportedLocaleLanguage.languageCode == locale?.languageCode &&
              supportedLocaleLanguage.countryCode == locale?.countryCode) {
            return supportedLocaleLanguage;
          }
        }
        return supportedLocales.first;
      },
      locale: Locale('en', 'PK'),
      navigatorKey: navigatorKey,
      debugShowCheckedModeBanner: false,
      title: 'University Hub',
      theme: lightMode,
      darkTheme: darkMode,
      themeMode: ThemeMode.system,
      home: StartPage(),
    );
  }
}
