import 'dart:async'; //import for Timer
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:uni_hub/services/notification_service.dart';
import 'package:uni_hub/themes/theme_data.dart';
import 'authentication/start_page.dart';
import 'package:fluttertoast/fluttertoast.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_background_service/flutter_background_service.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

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

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp();
//  await NotificationService.instance.initialize();
  await dotenv.load(fileName: ".env");
  checkConnectivity();

  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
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
