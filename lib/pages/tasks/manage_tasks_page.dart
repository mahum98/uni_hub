import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:uni_hub/components/notification_model.dart';
import 'package:uni_hub/components/task.dart';
import 'package:uni_hub/components/user.dart';

import '../../components/club.dart';

class ManageTasksPage extends StatefulWidget {
  final String eventId;
  final bool isAdmin;
  final String clubId;
  const ManageTasksPage(
      {super.key,
      required this.eventId,
      required this.isAdmin,
      required this.clubId});

  @override
  State<ManageTasksPage> createState() => _ManageTasksPageState();
}

class _ManageTasksPageState extends State<ManageTasksPage> {
  final currentUser = FirebaseAuth.instance.currentUser!;

  Future<void> _assignTask(String description, List<String> assignedTo) async {
    final task = {
      'description': description,
      'assignedTo': assignedTo,
      'assignedBy': currentUser.uid,
      'eventId': widget.eventId,
      'status': 'to do',
    };
    await TasksCollection.tasksRef.add(task);

    for (var userId in assignedTo) {
      FirebaseFirestore.instance.collection('notifications').add({
        'notificationID': FieldPath.documentId,
        'receiverId': userId,
        'senderId': currentUser.uid,
        'message': 'You have been assigned a new task: $description',
        'timestamp': DateTime.now().toString(),
        'isRead': false,
        'type': 'task_assignment',
      });
    }
    ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Task assigned successfully.")));
  }

  Future<void> _updateTaskStatus(String taskId, String newStatus) async {
    await TasksCollection.tasksRef.doc(taskId).update({'status': newStatus});
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text("Task marked as $newStatus.")));
  }

  Future<List<String>> getUsernames(List<String> assignedTo) async {
    final List<String> names = [];
    for (String uid in assignedTo) {
      final name = await StudentUsersCollection().getUsername(uid);
      names.add(name);
    }
    return names;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Task Management')),
      body: StreamBuilder<QuerySnapshot>(
        stream: TasksCollection().getTasksByEvent(widget.eventId),
        builder: (context, snapshot) {
          if (!snapshot.hasData)
            return const Center(child: CircularProgressIndicator());
          final tasks = snapshot.data!.docs;

          return ListView(
            children: tasks.map((doc) {
              final task = doc.data() as Map<String, dynamic>;
              final assignedTo = List<String>.from(task['assignedTo']);
              final isAssignedToMe = assignedTo.contains(currentUser.uid);
              final isCompleted = task['status'] == 'completed';
              //final names = getUsernames(assignedTo);
              // Expand/collapse state for each task
              bool isExpanded = false;

              return StatefulBuilder(
                builder: (context, setState) {
                  return Dismissible(
                    key: Key(doc.id),
                    direction: widget.isAdmin
                        ? DismissDirection.endToStart
                        : DismissDirection.none,
                    confirmDismiss: (direction) async {
                      if (!widget.isAdmin) return false;
                      return await showDialog(
                        context: context,
                        builder: (context) => AlertDialog(
                          title: const Text("Confirm Deletion"),
                          content: const Text(
                              "Are you sure you want to delete this task?"),
                          actions: [
                            TextButton(
                              onPressed: () => Navigator.of(context).pop(false),
                              child: const Text("Cancel"),
                            ),
                            TextButton(
                              onPressed: () => Navigator.of(context).pop(true),
                              child: const Text("Delete"),
                            ),
                          ],
                        ),
                      );
                    },
                    onDismissed: (direction) {
                      TasksCollection.tasksRef.doc(doc.id).delete();
                    },
                    child: GestureDetector(
                      onTap: () => setState(() => isExpanded = !isExpanded),
                      child: Card(
                        color: isCompleted ? Colors.green[100] : null,
                        child: Column(
                          children: [
                            ListTile(
                              title: isExpanded
                                  ? Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(task['description']),
                                        const SizedBox(height: 4),
                                        Text(
                                          'Assigned to:',
                                          style: TextStyle(
                                              fontWeight: FontWeight.normal),
                                        ),
                                        FutureBuilder(
                                            future: getUsernames(assignedTo),
                                            builder: (context, snapshot) {
                                              if (snapshot.connectionState ==
                                                  ConnectionState.waiting)
                                                return Text('...');
                                              return Text(
                                                  snapshot.data!.join('\n'));
                                            }),
                                      ],
                                    )
                                  : Text(task['description'],
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                          fontWeight: FontWeight.bold)),
                              subtitle: Text('Status: ${task['status']}'),
                              trailing: isCompleted
                                  ? const Icon(Icons.check_circle,
                                      color: Colors.green)
                                  : isAssignedToMe
                                      ? DropdownButton<String>(
                                          elevation: 5,
                                          value: task['status'],
                                          items: [
                                            'to do',
                                            'in progress',
                                            'completed'
                                          ]
                                              .map((status) => DropdownMenuItem(
                                                    value: status,
                                                    child: Text(status),
                                                  ))
                                              .toList(),
                                          onChanged: (value) async {
                                            if (value == 'completed') {
                                              final confirm = await showDialog(
                                                context: context,
                                                builder: (context) =>
                                                    AlertDialog(
                                                  title: const Text(
                                                      "Confirm Completion"),
                                                  content: const Text(
                                                      "Are you sure you want to mark this task as completed? This action cannot be undone."),
                                                  actions: [
                                                    TextButton(
                                                      onPressed: () =>
                                                          Navigator.of(context)
                                                              .pop(false),
                                                      child:
                                                          const Text("Cancel"),
                                                    ),
                                                    TextButton(
                                                      onPressed: () =>
                                                          Navigator.of(context)
                                                              .pop(true),
                                                      child: const Text(
                                                          "Complete"),
                                                    ),
                                                  ],
                                                ),
                                              );

                                              if (confirm) {
                                                _updateTaskStatus(
                                                    doc.id, value!);
                                              }
                                            } else {
                                              _updateTaskStatus(doc.id, value!);
                                            }
                                          },
                                        )
                                      : null,
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                },
              );
            }).toList(),
          );
        },
      ),
      floatingActionButton: widget.isAdmin
          ? FloatingActionButton(
              onPressed: () => _showAssignTaskDialog(),
              child: const Icon(Icons.add),
            )
          : null,
    );
  }

  void _showAssignTaskDialog() async {
    final descriptionController = TextEditingController();
    List<ClubMember> members =
        await ClubsCollection().fetchClubMembers(widget.clubId);
    ClubMember? selectedMember;

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text("Assign New Task"),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: descriptionController,
              decoration: const InputDecoration(labelText: "Task Description"),
            ),
            DropdownButtonFormField<ClubMember>(
              value: selectedMember,
              items: members.map((member) {
                return DropdownMenuItem(
                  value: member,
                  child: Text(member.userName),
                );
              }).toList(),
              onChanged: (value) => setState(() => selectedMember = value),
              decoration: const InputDecoration(labelText: "Assign To"),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text("Cancel"),
          ),
          ElevatedButton(
            onPressed: () {
              final description = descriptionController.text.trim();
              if (description.isNotEmpty && selectedMember != null) {
                _assignTask(description, [selectedMember!.userID]);
                Navigator.pop(context);
              }
            },
            child: const Text("Assign"),
          ),
        ],
      ),
    );
  }
}
