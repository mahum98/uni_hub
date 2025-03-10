import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:intl/intl.dart';
import 'package:uni_hub/components/task.dart';
import 'package:uni_hub/components/user.dart';

import '../../components/club.dart';
import '../../services/fcm.dart';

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

  Future<void> _assignTask(
      String description, List<String> assignedTo, DateTime deadline) async {
    final task = {
      'description': description,
      'assignedTo': assignedTo,
      'assignedBy': currentUser.uid,
      'eventId': widget.eventId,
      'status': 'to do',
      'deadline': Timestamp.fromDate(deadline), // Store as Firestore Timestamp
    };
    await TasksCollection.tasksRef.add(task);
// needs to DRY
    for (var userId in assignedTo) {
      FirebaseFirestore.instance.collection('notifications').add({
        'notificationID': FieldPath.documentId,
        'receiverId': userId,
        'senderId': currentUser.uid,
        'message': 'You have been assigned a new task: $description',
        'timestamp': DateFormat('MMM d, yyyy, h:mm a').format(DateTime.now()),
        'isRead': false,
        'type': 'task_assignment',
      });
      final receiverToken = await StudentUsersCollection().getFcmToken(userId);
      await FCMService().sendNotificationViaFCM(receiverToken, 'New Task',
          'you have been assigned a new task: $description', {
        'senderId': currentUser.uid,
        'eventId': widget.eventId,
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

    if (newStatus == 'completed') {
      try {
        // Fetch the task document to get assignedBy and description
        final taskDoc = await TasksCollection.tasksRef.doc(taskId).get();
        if (!taskDoc.exists) return;

        final taskData = taskDoc.data() as Map<String, dynamic>;
        final adminId =
            taskData['assignedBy'] as String; // The admin who assigned the task
        final taskDescription = taskData['description'] as String;
        final eventId = taskData['eventId'];
        final currentUserName =
            await StudentUsersCollection().getUsername(currentUser.uid);

        // Add notification to Firestore
        final notificationDocRef =
            FirebaseFirestore.instance.collection('notifications').doc();
        await notificationDocRef.set({
          'notificationID': notificationDocRef.id,
          'senderId': currentUser.uid,
          'receiverId': adminId,
          'type': 'task_completion',
          'eventId': eventId,
          'timestamp': DateFormat('MMM d, yyyy, h:mm a').format(DateTime.now()),
          'message': 'Task completed by $currentUserName: $taskDescription',
          'isRead': false,
        });

        // Fetch admin's FCM token
        final adminToken = await StudentUsersCollection().getFcmToken(adminId);
        if (adminToken.isNotEmpty) {
          await FCMService().sendNotificationViaFCM(
            adminToken,
            'Task Completed by $currentUserName',
            taskDescription,
            {
              'type': 'task_completion',
              'taskId': taskId,
              'eventId': eventId,
              'senderId': currentUser.uid,
            },
          );
        }
      } catch (e) {
        print('Failed to send task completion notification: $e');
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text("Failed to notify admin: $e")),
        );
      }
    }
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
              // Check for overdue status
              final deadline = (task['deadline'] as Timestamp?)?.toDate();
              final isOverdue = !isCompleted &&
                  deadline != null &&
                  deadline.isBefore(DateTime.now());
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
                        // Apply red background for overdue tasks
                        color: isOverdue
                            ? Colors.red[100]
                            : isCompleted
                                ? Colors.green[100]
                                : null,
                        child: Column(
                          children: [
                            ListTile(
                              title: isExpanded
                                  ? Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          task['description'],
                                          style: TextStyle(
                                            color: isOverdue
                                                ? Colors.red[900]
                                                : null,
                                          ),
                                        ),
                                        const SizedBox(height: 4),
                                        Text(
                                          'Assigned to:',
                                          style: TextStyle(
                                            fontWeight: FontWeight.normal,
                                            color: isOverdue
                                                ? Colors.red[900]
                                                : null,
                                          ),
                                        ),
                                        FutureBuilder(
                                          future: getUsernames(assignedTo),
                                          builder: (context, snapshot) {
                                            if (snapshot.connectionState ==
                                                ConnectionState.waiting)
                                              return Text('...');
                                            return Text(
                                              snapshot.data!.join('\n'),
                                              style: TextStyle(
                                                color: isOverdue
                                                    ? Colors.red[900]
                                                    : null,
                                              ),
                                            );
                                          },
                                        ),
                                        if (deadline != null) ...[
                                          const SizedBox(height: 4),
                                          Text(
                                            'Deadline: ${DateFormat('MMM d, yyyy').format(deadline)}',
                                            style: TextStyle(
                                              color: isOverdue
                                                  ? Colors.red[900]
                                                  : null,
                                              fontStyle: isOverdue
                                                  ? FontStyle.italic
                                                  : null,
                                            ),
                                          ),
                                        ],
                                      ],
                                    )
                                  : Text(
                                      task['description'],
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontWeight: FontWeight.bold,
                                        color:
                                            isOverdue ? Colors.red[900] : null,
                                      ),
                                    ),
                              subtitle: Text(
                                'Status: ${task['status']}',
                                style: TextStyle(
                                  color: isOverdue ? Colors.red[900] : null,
                                ),
                              ),
                              trailing: isCompleted
                                  ? const Icon(Icons.check_circle,
                                      color: Colors.green)
                                  /*: isOverdue
                                      ? const Icon(Icons.warning,
                                          color: Colors.red)*/
                                      : isAssignedToMe
                                          ? DropdownButton<String>(
                                              elevation: 5,
                                              value: task['status'],
                                              items: [
                                                'to do',
                                                'in progress',
                                                'completed'
                                              ]
                                                  .map((status) =>
                                                      DropdownMenuItem(
                                                        value: status,
                                                        child: Text(status),
                                                      ))
                                                  .toList(),
                                              onChanged: (value) async {
                                                if (value == 'completed') {
                                                  final confirm =
                                                      await showDialog(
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
                                                              Navigator.of(
                                                                      context)
                                                                  .pop(false),
                                                          child: const Text(
                                                              "Cancel"),
                                                        ),
                                                        TextButton(
                                                          onPressed: () =>
                                                              Navigator.of(
                                                                      context)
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
                                                  _updateTaskStatus(
                                                      doc.id, value!);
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
    DateTime selectedDeadline = DateTime.now(); // Default to current date

    showDialog(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setState) => AlertDialog(
          title: const Text("Assign New Task"),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: descriptionController,
                decoration:
                    const InputDecoration(labelText: "Task Description"),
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
              const SizedBox(height: 16),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    "Deadline: ${DateFormat('MMM d, yyyy').format(selectedDeadline)}",
                    style: const TextStyle(fontSize: 16),
                  ),
                  TextButton(
                    onPressed: () async {
                      final picked = await showDatePicker(
                        context: context,
                        initialDate: selectedDeadline,
                        firstDate: DateTime.now(),
                        lastDate: DateTime.now().add(const Duration(days: 365)),
                      );
                      if (picked != null) {
                        setState(() => selectedDeadline = picked);
                      }
                    },
                    child: const Text("Pick Date"),
                  ),
                ],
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
                  _assignTask(
                      description, [selectedMember!.userID], selectedDeadline);
                  Navigator.pop(context);
                }
              },
              child: const Text("Assign"),
            ),
          ],
        ),
      ),
    );
  }
}
