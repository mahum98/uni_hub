import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:fluttertoast/fluttertoast.dart';
import 'package:uni_hub/appManagerPages/manage_requests_page.dart';
import '../../themes/custom_scaffold.dart';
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
    setState(() {});
  }

  void _adminLogOut() async {
    try {
      await _appManagerAuth.managerSignOut();
      if (!mounted) return;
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
    return CustomScaffold(
      appBar: AppBar(
        title: const Text('App Manager Dashboard'),
        leading: Builder(
          builder: (context) => IconButton(
            icon: Icon(Icons.menu),
            onPressed: () {
              Scaffold.of(context).openDrawer();
            },
          ),
        ),
      ),
      drawer: Drawer(
        backgroundColor: Theme.of(context).colorScheme.surface,
        child: ListView(
          padding: EdgeInsets.zero,
          children: [
            DrawerHeader(
              child: Text(''),
            ),
            ListTile(
              leading: Icon(Icons.home),
              title: Text('Home'),
              onTap: () {
                Navigator.pop(context);
              },
            ),
            ListTile(
              leading: Icon(Icons.calendar_month_rounded),
              title: Text('Calendar'),
              onTap: () {
                Navigator.pop(context);
              },
            ),
            ListTile(
              leading: Icon(Icons.settings),
              title: Text('Settings'),
              onTap: () {
                Navigator.pop(context);
              },
            ),
            SizedBox(
              height: 120,
            ),
            ListTile(
              leading: Icon(Icons.logout),
              title: Text('Logout'),
              onTap: () {
                _adminLogOut();
              },
            ),
          ],
        ),
      ),
      body: Padding(
        padding: const EdgeInsets.all(20.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(height: 20),
            Text(
              "Hello Admin! Nice to see you again.",
              style: TextStyle(fontSize: 18),
            ),
            SizedBox(height: 40),
            Expanded(
              child: GridView.count(
                crossAxisCount: 2,
                mainAxisSpacing: 16,
                crossAxisSpacing: 16,
                children: [
                  _buildDashboardItem(
                      context, Icons.show_chart, "Analytics", AnalyticsPage()),
                  _buildDashboardItem(context, Icons.emoji_events,
                      "Achievements", AchievementsPage()),
                  _buildDashboardItem(
                      context, Icons.groups, "Clubs", ManageClubsPage()),
                  _buildDashboardItem(
                      context, Icons.group, "Users", ManageUsersPage()),
/*
                  _buildDashboardItem(
                      context, Icons.person_pin_sharp, "Requests", ManageRequestsPage()),
*/
                  _buildDashboardItem(context, Icons.report_gmailerrorred_sharp,
                      "Reports", ManageReportsPage()),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDashboardItem(
      BuildContext context, IconData icon, String label, Widget page) {
    return GestureDetector(
      onTap: () {
        Navigator.push(
          context,
          MaterialPageRoute(builder: (context) => page),
        );
      },
      child: Container(
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.primary,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon,
                color: Theme.of(context).colorScheme.onPrimary, size: 40),
            SizedBox(height: 10),
            Text(
              label,
              style: TextStyle(color: Colors.white, fontSize: 16),
            ),
          ],
        ),
      ),
    );
  }
}

class AnalyticsPage extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text("Analytics")),
      body: Center(child: Text("Analytics Page")),
    );
  }
}

class AchievementsPage extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text("Achievements")),
      body: Center(child: Text("Achievements Page")),
    );
  }
}

class ClubsPage extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text("Clubs")),
      body: Center(child: Text("Clubs Page")),
    );
  }
}
