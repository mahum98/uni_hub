import 'package:firebase_analytics/firebase_analytics.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:uni_hub/pages/clubs/my_clubs_page.dart';
import 'package:uni_hub/pages/events/my_events_page.dart';
import 'package:uni_hub/pages/home/feedpage.dart';
import 'package:uni_hub/pages/tasks/my_tasks_page.dart';

import '../../services/notification_service.dart';
import '../chats/chats_page.dart';

class Homepage extends StatefulWidget {
  const Homepage({super.key});

  @override
  State<Homepage> createState() => _HomePageState();
}

class _HomePageState extends State<Homepage> {
  final FirebaseAnalytics analytics = FirebaseAnalytics.instance;
  int _selectedIndex = 0; // Default to FeedPage
  String? userId;

  @override
  void initState() {
    super.initState();
    analytics.setAnalyticsCollectionEnabled(true);
    _getUserId();
    getFCMToken();
  }

  // Fetch the current user's ID from Firebase Auth
  void _getUserId() {
    final user = FirebaseAuth.instance.currentUser;
    if (user != null) {
      setState(() {
        userId = user.uid;
      });
    }
  }

  void getFCMToken() async {
    await NotificationService.instance.initialize();
  }

  List<Widget> get _pages => [
        FeedPage(),
        MyEventsPage(userID: userId ?? ""),
        MyClubsPage(),
        MyTasksPage(),
        ChatsPage(),
      ];

  void _onItemTapped(int index) {
    setState(() {
      _selectedIndex = index;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
        body: _pages[_selectedIndex],
        bottomNavigationBar: ClipRRect(
          borderRadius: const BorderRadius.only(
            topLeft: Radius.circular(30.0),
            topRight: Radius.circular(30.0),
          ), // Display selected page
          child: BottomNavigationBar(
            currentIndex: _selectedIndex,
            onTap: _onItemTapped, // Navigate to selected page
            type: BottomNavigationBarType.fixed,
            items: const [
              BottomNavigationBarItem(
                icon: Icon(Icons.home),
                label: 'Home',
              ),
              BottomNavigationBarItem(
                icon: Icon(Icons.star),
                label: 'Events',
              ),
              BottomNavigationBarItem(
                icon: Icon(Icons.group),
                label: 'Clubs',
              ),
              BottomNavigationBarItem(
                icon: Icon(Icons.task_alt_sharp),
                label: 'Tasks',
              ),
              BottomNavigationBarItem(
                icon: Icon(Icons.chat_bubble),
                label: 'Chats',
              ),
            ],
          ),
        ));
  }
}
