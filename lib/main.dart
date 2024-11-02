import 'package:flutter/material.dart';

import 'package:firebase_core/firebase_core.dart';
import 'package:uni_hub/authentication/login_page.dart';
import 'package:uni_hub/authentication/start_page.dart';
import 'package:uni_hub/services/auth_wrapper.dart';

import 'package:uni_hub/themes/theme_data.dart';

import 'authentication/login_page.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp();
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  // This widget is the root of your application.
  @override
  Widget build(BuildContext context) {
    return MaterialApp(
    debugShowCheckedModeBanner: false,
      title: 'University Hub',
      theme: lightMode, // Light theme
      darkTheme: darkMode, // Dark theme
      themeMode: ThemeMode.system,
      home: const AuthWrapper(),
    );
  }
}

