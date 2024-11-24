import 'package:flutter/material.dart';
import 'package:fluttertoast/fluttertoast.dart';
import 'package:uni_hub/appManagerPages/app_manager_notifications.dart';
import '../authentication/login_page.dart';
import '../services/appManager_auth.dart';

class AppManagerHomePage extends StatefulWidget {
  const AppManagerHomePage({super.key});

  @override
  State<AppManagerHomePage> createState() => _AppManagerHomePageState();
}

class _AppManagerHomePageState extends State<AppManagerHomePage> {
  String? userId;
  final AppManagerAuth _appManagerAuth = AppManagerAuth();

  // Initialize user state when the page loads
  @override
  void initState() {
    super.initState();
    _initializeUser();
  }

  // Fetch the current user's ID (if applicable)
  void _initializeUser() async {
    userId = await _appManagerAuth.getCurrentUserId();
    setState(() {}); // Update UI after getting user data
  }

  // Log out method
  void _adminLogOut() async {
    try {
      await _appManagerAuth.managerSignOut();
      if (!mounted) return; // Ensure the widget is still mounted before navigating
      // Navigate to LoginPage after signing out
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (context) => LoginPage()),
      );
    } catch (e) {
      // Show error message on sign out failure
      Fluttertoast.showToast(
        msg: 'Error signing out. Please try again.',
        toastLength: Toast.LENGTH_LONG,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        elevation: 0,
        title: const Text('App Manager Home'),
      ),
      drawer: Drawer(
        child: ListView(
          padding: EdgeInsets.zero,
          children: [
            // Drawer Header
            DrawerHeader(
              decoration: BoxDecoration(
                color: Colors.blue,
              ),
              child: Text(
                'App Manager Menu',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 24,
                ),
              ),
            ),
            // Notifications Option
            ListTile(
              leading: Icon(Icons.notifications),
              title: Text('Notifications'),
              onTap: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) => AdminNotificationsPage(),
                  ),
                );
              },
            ),
            // Logout Option
            ListTile(
              leading: Icon(Icons.logout_outlined),
              title: Text('Logout'),
              onTap: _adminLogOut, // Call the logout method
            ),
          ],
        ),
      ),
      body: Center(
        child: Text(
          userId == null ? 'Loading user data...' : 'App Manager Homepage',
        ),
      ),
    );
  }
}
