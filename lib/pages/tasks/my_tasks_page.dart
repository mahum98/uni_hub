import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:uni_hub/components/event.dart';
import 'package:uni_hub/components/task.dart';
import '../../themes/custom_scaffold.dart';
import 'manage_tasks_page.dart';

class MyTasksPage extends StatefulWidget {
  @override
  State<MyTasksPage> createState() {
    return MyTasksPageState();
  }
}

class MyTasksPageState extends State<MyTasksPage> {
  final String? currentUserId = FirebaseAuth.instance.currentUser?.uid;

  @override
  Widget build(BuildContext context) {
    return CustomScaffold(
      appBar: AppBar(title: Text('My Tasks')),
      body: StreamBuilder<QuerySnapshot>(
        stream: TasksCollection().getTasksByUser(currentUserId!),
        builder: (context, taskSnapshot) {
          if (taskSnapshot.connectionState == ConnectionState.waiting) {
            return Center(child: CircularProgressIndicator());
          }

          if (!taskSnapshot.hasData || taskSnapshot.data!.docs.isEmpty) {
            return Center(child: Text('No tasks assigned to you.'));
          }
// Count occurrences of each eventId
          final Map<String, int> eventIdCounts = {};

          for (var task in taskSnapshot.data!.docs) {
            if (task['assignedTo'].contains(currentUserId) &&
                task['status'] != 'completed') {
              final eventId = task['eventId'] as String;
              eventIdCounts[eventId] = (eventIdCounts[eventId] ?? 0) + 1;
            }
          }

          return FutureBuilder<List<DocumentSnapshot>>(
            future:
                TasksCollection().getEventsByIds(eventIdCounts.keys.toList()),
            builder: (context, eventSnapshot) {
              if (eventSnapshot.connectionState == ConnectionState.waiting) {
                return Center(child: CircularProgressIndicator());
              }

              if (!eventSnapshot.hasData || eventSnapshot.data!.isEmpty) {
                return Center(child: Text('No pending tasks.'));
              }

              final events = eventSnapshot.data!;

              return ListView.builder(
                itemCount: events.length,
                itemBuilder: (context, index) {
                  final event = events[index];
                  return ListTile(
                      title: Text(event[
                          'eventName']), // Assuming 'name' is a field in your event document
                      subtitle: Text(event['description']),
                      trailing: CircleAvatar(
                          backgroundColor: Colors.lightBlue,
                          child: Text(eventIdCounts[event.id].toString())),
                      onTap: () => Navigator.push(
                          context,
                          MaterialPageRoute(
                              builder: (context) => ManageTasksPage(
                                    eventId: event.id,
                                    isAdmin: event['postedBy'] == currentUserId,
                                    clubId: event['clubID'],
                                  ))));
                },
              );
            },
          );
        },
      ),
    );
  }
}
