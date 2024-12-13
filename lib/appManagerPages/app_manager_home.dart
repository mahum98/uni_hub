import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:fluttertoast/fluttertoast.dart';
import 'package:uni_hub/appManagerPages/app_manager_notifications.dart';
import 'package:uni_hub/appManagerPages/manage_reports_page.dart';
import 'package:uni_hub/appManagerPages/manage_clubs_page.dart';
import 'package:uni_hub/appManagerPages/manage_users_page.dart';
import 'package:uni_hub/appManagerPages/manage_calendar_page.dart';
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
  String userName = 'App Manager';
  @override
  void initState() {
    super.initState();
    _initializeUser();
  }

  void _initializeUser() async {
    userId = await _appManagerAuth.getCurrentUserId();
    final mgr = await FirebaseFirestore.instance
        .collection('appManagers')
        .doc(userId)
        .get();
    userName = mgr['managerName'];
    setState(() {}); // Update UI after getting user data
  }

  void _adminLogOut() async {
    try {
      await _appManagerAuth.managerSignOut();
      if (!mounted)
        return; // Ensure the widget is still mounted before navigating
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (context) => LoginPage()),
      );
    } catch (e) {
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
        backgroundColor: Colors.blue,
        title: const Text('App Manager Dashboard'),
        actions: [
          IconButton(
            icon: Icon(Icons.logout),
            onPressed: _adminLogOut, // Log out action
          ),
        ],
      ),
      body: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Welcome Text
            Text(
              'Welcome, ${userName}!',
              style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 16),

            // Grid View for Options
            Expanded(
              child: GridView.count(
                crossAxisCount: 2,
                crossAxisSpacing: 16,
                mainAxisSpacing: 16,
                children: [
                  _buildFeatureCard(
                    icon: Icons.notifications,
                    title: 'Notifications',
                    color: Colors.blue,
                    onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (context) => AdminNotificationsPage(),
                      ),
                    ),
                  ),
                  _buildFeatureCard(
                    icon: Icons.report,
                    title: 'Manage Reports',
                    color: Colors.red,
                    onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (context) => ManageReportsPage(),
                      ),
                    ),
                  ),
                  _buildFeatureCard(
                    icon: Icons.groups,
                    title: 'Manage Clubs',
                    color: Colors.green,
                    onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (context) => ManageClubsPage(),
                      ),
                    ),
                  ),
                  _buildFeatureCard(
                    icon: Icons.person,
                    title: 'Manage Users',
                    color: Colors.orange,
                    onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (context) => ManageUsersPage(),
                      ),
                    ),
                  ),
                  _buildFeatureCard(
                    icon: Icons.calendar_today,
                    title: 'Manage Calendar',
                    color: Colors.purple,
                    onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (context) => ManageCalendarPage(),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  // Helper method to create a card for each feature
  Widget _buildFeatureCard({
    required IconData icon,
    required String title,
    required Color color,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Card(
        elevation: 4,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        color: color.withOpacity(0.9),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 48, color: Colors.white),
            const SizedBox(height: 8),
            Text(
              title,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: Colors.white,
                fontSize: 16,
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
