import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:uni_hub/components/user.dart';
import 'package:uni_hub/events/event.dart';
import 'package:uni_hub/events/registered_users_page.dart';
import 'package:uni_hub/themes/searched_scaffold.dart';

class EventPage extends StatefulWidget {
  final Event event;

  const EventPage({Key? key, required this.event}) : super(key: key);

  @override
  State<EventPage> createState() => _EventPageState();
}

class _EventPageState extends State<EventPage> {
  late Future<bool> isClubAdminFuture;
  List<Map<String, dynamic>> _events = [];


  @override
  void initState() {
    super.initState();
    isClubAdminFuture = _checkIfUserIsClubAdmin();
  }

  Future<bool> _checkIfUserIsClubAdmin() async {
    try {
      final event = widget.event;
      final clubID = event.clubID; // Ensure the `clubID` exists in `event`
      if (clubID == null) {
        return false;
      }

      // Fetch clubMembers subcollection
      final clubMembersSnapshot = await FirebaseFirestore.instance
          .collection('clubs')
          .doc(clubID)
          .collection('clubMembers')
          .where('role', isEqualTo: 'admin')
          .get();

      final currentUserID = FirebaseAuth.instance.currentUser?.uid;

      // Check if the current user is the admin
      for (var doc in clubMembersSnapshot.docs) {
        if (doc.id == currentUserID) {
          return true;
        }
      }

      return false;
    } catch (e) {
      print("Error checking admin status: $e");
      return false;
    }
  }

  Future<String> _fetchPosterUsername() async {
    return await StudentUsersCollection().getUsername(widget.event.postedBy);
  }

  Future<int> _getRegisteredUsersCount() async {
    try {
      final snapshot = await FirebaseFirestore.instance
          .collection('events')
          .doc(widget.event.eventID)
          .collection('registeredUsers')
          .get();
      return snapshot.size;
    } catch (e) {
      print("Error fetching registered users count: $e");
      return 0;
    }
  }
  // Future<void> registerToEvent(String eventID) async {
  //   final String userID = FirebaseAuth.instance.currentUser!.uid;
  //
  //   try {
  //     // Fetch current user's data (e.g., username)
  //     final userDoc = await FirebaseFirestore.instance.collection('users').doc(userID).get();
  //     final String userName = userDoc['username'] ?? 'Unknown User';
  //
  //     // Fetch event data (now including 'eventDateTime' and 'happened' field)
  //     final eventDoc = await FirebaseFirestore.instance.collection('events').doc(eventID).get();
  //     final eventData = eventDoc.data() as Map<String, dynamic>;
  //
  //     if (eventData == null) {
  //       throw Exception("Event data not found");
  //     }
  //
  //     // Register user to the event using EventCollection
  //     final eventCollection = EventCollection();
  //     await eventCollection.registerUserToEvent(eventID, userID, userName, eventData);
  //
  //     // Register user to the event in their "registeredEvents" subcollection using StudentUsersCollection
  //     final studentUsersCollection = StudentUsersCollection();
  //
  //     // Store the event registration in the "registeredEvents" subcollection
  //     await studentUsersCollection.registerUserToEvent(eventID, userID, eventData);
  //
  //     ScaffoldMessenger.of(context).showSnackBar(
  //       const SnackBar(content: Text('Registered successfully!')),
  //     );
  //   } catch (e) {
  //     ScaffoldMessenger.of(context).showSnackBar(
  //       SnackBar(content: Text('Failed to register: $e')),
  //     );
  //   }
  // }

  Widget _buildRegisteredUsersSection() {
    return FutureBuilder<bool>(
      future: isClubAdminFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const CircularProgressIndicator();
        }
        if (snapshot.hasError) {
          return Text("Error: ${snapshot.error}");
        }
        if (snapshot.data == true) {
          return FutureBuilder<int>(
            future: _getRegisteredUsersCount(),
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) {
                return const CircularProgressIndicator();
              }
              if (snapshot.hasError) {
                return Text("Error: ${snapshot.error}");
              }

              final count = snapshot.data ?? 0;
              return TextButton(
                onPressed: count > 0
                    ? () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) => RegisteredUsersPage(event: widget.event),
                  ),
                )
                    : null,
                child: Text(
                  "Registered Users: $count",
                  style: TextStyle(
                    fontSize: 18,
                    color: count > 0
                        ? Theme.of(context).colorScheme.primary
                        : Theme.of(context).disabledColor,
                  ),
                ),
              );

            },
          );
        }
        return const SizedBox.shrink();
      },
    );
  }

  Widget _detailRow(IconData icon, String label, String value) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 26),
        const SizedBox(width: 12),
        Expanded(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: Colors.grey,
                ),
              ),
              const SizedBox(width: 20),
              Text(
                value,
                style: const TextStyle(fontSize: 16),
              ),
            ],
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    DateTime eventDateTime = widget.event.eventDate.toDate();
    String formattedDate = DateFormat('MMMM dd, yyyy').format(eventDateTime);
    String formattedTime = DateFormat('h:mm a').format(eventDateTime);

    return SearchedScaffold(
      appBar: AppBar(
        title: const Text('Event Details'),
      ),
      body: Stack(
        children: [
          Padding(
            padding: const EdgeInsets.all(16.0),
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const SizedBox(height: 16),
                  Text(
                    'Event: ${widget.event.eventName}',
                    style: const TextStyle(
                      fontSize: 28,
                      fontWeight: FontWeight.bold,
                    ),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 26),
                  _buildRegisteredUsersSection(),
                  Card(
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    elevation: 3,
                    child: Padding(
                      padding: const EdgeInsets.all(16.0),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _detailRow(Icons.calendar_today, "Date", formattedDate),
                          Divider(
                            height: 32,
                            color: Theme.of(context).colorScheme.surface,
                          ),
                          _detailRow(Icons.access_time, "Time", formattedTime),
                          Divider(
                            height: 32,
                            color: Theme.of(context).colorScheme.surface,
                          ),
                          _detailRow(Icons.category, "Type", widget.event.eventType),
                          Divider(
                            height: 32,
                            color: Theme.of(context).colorScheme.surface,
                          ),
                          _detailRow(Icons.location_on, "Location", widget.event.location),
                          Divider(
                            height: 32,
                            color: Theme.of(context).colorScheme.surface,
                          ),
                          _detailRow(
                            Icons.public,
                            "Public Event",
                            widget.event.isPublic ? "Yes" : "No",
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Card(
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    elevation: 3,
                    child: Padding(
                      padding: const EdgeInsets.all(16.0),
                      child: Row(
                        children: [
                          const Icon(Icons.person, size: 26),
                          const SizedBox(width: 8),
                          FutureBuilder<String>(
                            future: _fetchPosterUsername(),
                            builder: (context, snapshot) {
                              if (snapshot.connectionState == ConnectionState.waiting) {
                                return const Text('Loading...', style: TextStyle(fontSize: 16));
                              } else if (snapshot.hasError) {
                                return const Text('Error fetching user', style: TextStyle(fontSize: 16));
                              } else if (snapshot.hasData) {
                                return Text(
                                  'Posted by: ${snapshot.data}',
                                  style: const TextStyle(fontSize: 16),
                                );
                              } else {
                                return const Text('Posted by: Unknown', style: TextStyle(fontSize: 16));
                              }
                            },
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 60),
                ],
              ),
            ),
          ),
          Positioned(
            bottom: 20,
            left: 0,
            right: 0,
            child: Center(
              child: FloatingActionButton.extended(
                onPressed: () async {
                  // try {
                  //   await registerToEvent(widget.event.eventID);
                  // } catch (e) {
                  //   ScaffoldMessenger.of(context).showSnackBar(
                  //     SnackBar(content: Text('Failed to register: $e')),
                  //  );
                  },
                  label: const Text('Register Now', style: TextStyle(fontWeight: FontWeight.bold)),
                icon: const Icon(Icons.event_available),
                backgroundColor: Theme.of(context).primaryColor,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(30)),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
