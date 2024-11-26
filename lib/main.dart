import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:uni_hub/themes/theme_data.dart';
import 'authentication/start_page.dart';
import 'package:fluttertoast/fluttertoast.dart';
import 'package:connectivity_plus/connectivity_plus.dart';

void checkConnectivity() {
  Connectivity().onConnectivityChanged.listen((List<ConnectivityResult> results) {
    // Check if the list has any elements (it should, but just in case)
    if (results.isNotEmpty) {
      ConnectivityResult result = results.first;
      if (result == ConnectivityResult.none) {
        Fluttertoast.showToast(msg: 'No internet connection!');
      } else {
        Fluttertoast.showToast(msg: 'Internet connection restored!');
      }
    }
  });

}


Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp();

  // Start monitoring connectivity before the app launches
  checkConnectivity();

  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'University Hub',
      theme: lightMode,
      darkTheme: darkMode,
      themeMode: ThemeMode.system,
      home: StartPage(),
    );
  }
}
