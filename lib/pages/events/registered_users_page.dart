import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:uni_hub/components/event.dart';
import 'package:uni_hub/pages/events/response_page.dart';

// Import your EventCollection

class RegisteredUsersPage extends StatelessWidget {
  final Event event;

  const RegisteredUsersPage({required this.event, Key? key}) : super(key: key);

  // Fetch registered users for an event
  Future<List<Map<String, dynamic>>> _getRegisteredUsers(Event event) async {
    try {
      final snapshot = await FirebaseFirestore.instance
          .collection('events')
          .doc(event.eventID)
          .collection('registeredUsers')
          .get();

      return snapshot.docs.map((doc) => doc.data()).toList();
    } catch (e) {
      print("Error fetching registered users: $e");
      return [];
    }
  }

  // Fetch registration requests for an event
  Future<List<Map<String, dynamic>>> _getRegistrationRequests(
      Event event) async {
    try {
      final snapshot = await FirebaseFirestore.instance
          .collection('events')
          .doc(event.eventID)
          .collection('registrationRequests')
          .get();

      return snapshot.docs
          .map((doc) => {
                ...doc.data(),
                'userId': doc.id,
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
      length:
          event.registrationForm != null && event.registrationForm!.isNotEmpty
              ? 2
              : 1,
      child: Scaffold(
        appBar: AppBar(
          title: Text("Users for ${event.eventName}"),
          bottom: TabBar(
            splashBorderRadius: BorderRadius.circular(10),
            indicatorSize: TabBarIndicatorSize.tab,
            labelColor: Colors.white60,
            unselectedLabelColor: Colors.black38,
            indicator: BoxDecoration(
                color: Theme.of(context).primaryColor,
                borderRadius: BorderRadius.only(
                    topLeft: Radius.circular(10),
                    topRight: Radius.circular(10))),
            tabs: [
              const Tab(text: "Registered Users"),
              if (event.registrationForm != null &&
                  event.registrationForm!.isNotEmpty)
                const Tab(text: "Responses"),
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
            // Tab 2: Responses or "Not applicable"
            if (event.registrationForm != null &&
                event.registrationForm!.isNotEmpty)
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
                    return const Center(child: Text("No responses yet."));
                  }
                  return ListView.builder(
                    itemCount: requests.length,
                    itemBuilder: (context, index) {
                      final request = requests[index];
                      final userId =
                          request['userId'] as String? ?? 'Unknown User ID';
                      final userName =
                          request['userName'] as String? ?? 'Unknown User';
                      final status = request['status'] as String? ?? 'Unknown';

                      return Card(
                        margin: EdgeInsets.symmetric(vertical: 4),
                        child: ListTile(
                          leading: const Icon(Icons.pending_actions),
                          title: Text(userName),
                          subtitle: Text("Status: $status"),
                          trailing: status == 'pending'
                              ? Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    IconButton(
                                      icon: Icon(Icons.check,
                                          color: Colors.green),
                                      onPressed: () async {
                                        final eventCollection =
                                            EventCollection();
                                        await eventCollection.approveRequest(
                                            event.eventID, userId, userName);
                                        ScaffoldMessenger.of(context)
                                            .showSnackBar(
                                          SnackBar(
                                              content: Text(
                                                  'Approved $userName for ${event.eventName}')),
                                        );
                                      },
                                    ),
                                    IconButton(
                                      icon:
                                          Icon(Icons.close, color: Colors.red),
                                      onPressed: () async {
                                        final eventCollection =
                                            EventCollection();
                                        await eventCollection.rejectRequest(
                                            event.eventID, userId);
                                        ScaffoldMessenger.of(context)
                                            .showSnackBar(
                                          SnackBar(
                                              content: Text(
                                                  'Rejected $userName for ${event.eventName}')),
                                        );
                                      },
                                    ),
                                  ],
                                )
                              : null,
                          onTap: () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (context) => ResponsePage(
                                  event: event,
                                  userId: userId,
                                  userName: userName,
                                  answers: request['answers']
                                          as Map<String, dynamic>? ??
                                      {},
                                ),
                              ),
                            );
                          },
                        ),
                      );
                    },
                  );
                },
              )
            else
              Center(child: Text("Not applicable")),
          ],
        ),
      ),
    );
  }
}
