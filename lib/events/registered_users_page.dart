import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'event.dart'; // Assuming Event class is defined here

class RegisteredUsersPage extends StatelessWidget {
  final Event event;

  const RegisteredUsersPage({required this.event, Key? key}) : super(key: key);

  Future<List<Map<String, dynamic>>> _getRegisteredUsers(Event event) async {
    try {
      QuerySnapshot snapshot = await FirebaseFirestore.instance
          .collection('events')
          .doc(event.eventID) // Using the event ID from the Event object
          .collection('registeredUsers')
          .get();

      return snapshot.docs.map((doc) => doc.data() as Map<String, dynamic>).toList();
    } catch (e) {
      print("Error fetching registered users: $e");
      return [];
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text("Registered Users for ${event.eventName}"),
      ),
      body: FutureBuilder<List<Map<String, dynamic>>>(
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
            return const Center(child: Text("No users have registered yet."));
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
    );
  }
}
