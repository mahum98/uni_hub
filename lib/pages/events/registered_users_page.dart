import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:uni_hub/components/event.dart';
import 'package:uni_hub/pages/events/response_page.dart';

class RegisteredUsersPage extends StatelessWidget {
  final Event event;

  const RegisteredUsersPage({required this.event, Key? key}) : super(key: key);

  // Fetch registered users for an event
  Future<List<Map<String, dynamic>>> _getRegisteredUsers(Event event) async {
    try {
      QuerySnapshot snapshot = await FirebaseFirestore.instance
          .collection('events')
          .doc(event.eventID)
          .collection('registeredUsers')
          .get();

      return snapshot.docs
          .map((doc) => doc.data() as Map<String, dynamic>)
          .toList();
    } catch (e) {
      print("Error fetching registered users: $e");
      return [];
    }
  }

  // Fetch registration requests for an event
  Future<List<Map<String, dynamic>>> _getRegistrationRequests(
      Event event) async {
    try {
      QuerySnapshot snapshot = await FirebaseFirestore.instance
          .collection('events')
          .doc(event.eventID)
          .collection('registrationRequests')
          .get();

      return snapshot.docs
          .map((doc) => {
                ...doc.data() as Map<String, dynamic>,
                'userID': doc.id, // Include the user ID for navigation
              })
          .toList();
    } catch (e) {
      print("Error fetching registration requests: $e");
      return [];
    }
  }

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: event.registrationForm != null ? 2 : 1,
      child: Scaffold(
        appBar: AppBar(
          title: Text("Users for ${event.eventName}"),
          bottom: TabBar(
            tabs: [
              const Tab(text: "Registered Users"),
              if (event.registrationForm != null) const Tab(text: "Requests"),
            ],
          ),
        ),
        body: TabBarView(
          children: [
            // Tab 1: Registered Users
            FutureBuilder<List<Map<String, dynamic>>>(
              future: _getRegisteredUsers(event),
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                }
                if (snapshot.hasError) {
                  return Center(child: Text("Error: ${snapshot.error}"));
                }
                final users = snapshot.data ?? [];
                if (users.isEmpty) {
                  return const Center(
                      child: Text("No users have registered yet."));
                }
                return ListView.builder(
                  itemCount: users.length,
                  itemBuilder: (context, index) {
                    final user = users[index];
                    return ListTile(
                      leading: const Icon(Icons.person),
                      title: Text(user['userName'] ?? "No name"),
                    );
                  },
                );
              },
            ),
            // Tab 2: Registration Requests (if applicable)
            if (event.registrationForm != null)
              FutureBuilder<List<Map<String, dynamic>>>(
                future: _getRegistrationRequests(event),
                builder: (context, snapshot) {
                  if (snapshot.connectionState == ConnectionState.waiting) {
                    return const Center(child: CircularProgressIndicator());
                  }
                  if (snapshot.hasError) {
                    return Center(child: Text("Error: ${snapshot.error}"));
                  }
                  final requests = snapshot.data ?? [];
                  if (requests.isEmpty) {
                    return const Center(child: Text("No requests yet."));
                  }
                  return ListView.builder(
                    itemCount: requests.length,
                    itemBuilder: (context, index) {
                      final request = requests[index];
                      return ListTile(
                        leading: const Icon(Icons.pending_actions),
                        title: Text(request['userName'] ?? "No name"),
                        subtitle: Text("Status: ${request['status']}"),
                        onTap: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (context) => ResponsePage(
                                event: event,
                                userID: request['userID'],
                                userName: request['userName'],
                                answers: request['answers'],
                              ),
                            ),
                          );
                        },
                      );
                    },
                  );
                },
              ),
          ],
        ),
      ),
    );
  }
}
