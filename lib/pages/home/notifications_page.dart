import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:fluttertoast/fluttertoast.dart';
import 'package:uni_hub/components/chat.dart';
import 'package:uni_hub/components/user.dart';
import 'package:uni_hub/pages/chats/chat_screen.dart';
import 'package:uni_hub/pages/home/searched_profile.dart';
import 'package:uni_hub/components/notification_model.dart';
import 'package:uni_hub/pages/tasks/my_tasks_page.dart';

class NotificationsPage extends StatefulWidget {
  @override
  State<NotificationsPage> createState() {
    return NotificationsPageState();
  }
}

class NotificationsPageState extends State<NotificationsPage> {
  final String? currentUserId = FirebaseAuth.instance.currentUser?.uid;

  // Mark a notification as read
  Future<void> markAsRead(BuildContext context, String notificationId) async {
    try {
      await NotificationModel.updateNotification(
          notificationId, {'isRead': true});
    } catch (e) {
      debugPrint('Error marking notification as read: $e');
      Fluttertoast.showToast(msg: 'Failed to mark notification as read.');
    }
  }

  // Delete a notification
  Future<void> deleteNotification(
      BuildContext context, String notificationId) async {
    try {
      await NotificationModel.deleteNotification(notificationId);
      Fluttertoast.showToast(msg: 'Notification deleted.');
    } catch (e) {
      debugPrint('Error deleting notification: $e');
      Fluttertoast.showToast(msg: 'Failed to delete notification.');
    }
  }

// delete all notifications
  Future<void> deleteAllNotifications(context) async {
    showDialog(
        context: context,
        builder: (context) {
          return AlertDialog(
            title: Text('Confirm'),
            content: Text('delete all notifications?'),
            actions: [
              ElevatedButton(
                  onPressed: () async => {
                        await NotificationModel.deleteAllNotifications(
                                currentUserId!)
                            .whenComplete(() => Fluttertoast.showToast(
                                msg: 'Notifications deleted.')),
                        setState(() {}),
                        Navigator.pop(context)
                      },
                  child: Text('Yes'))
            ],
          );
        });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    if (currentUserId == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Notifications')),
        body: const Center(child: Text('Please log in to view notifications.')),
      );
    }

    return Scaffold(
      appBar: AppBar(
          title:
              Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
        Text('Notifications'),
        IconButton(
          onPressed: () async => await deleteAllNotifications(context),
          icon: Icon(Icons.delete),
          color: Colors.black,
        )
      ])),
      body: StreamBuilder<List<NotificationModel>>(
        stream: NotificationModel.fetchNotifications(currentUserId!),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }

          if (snapshot.hasError) {
            debugPrint('Stream error: ${snapshot.error}');
            return const Center(
                child: Text('Something went wrong. Please try again later.'));
          }

          final notifications = snapshot.data;

          if (notifications == null || notifications.isEmpty) {
            return const Center(child: Text('No notifications available.'));
          }

          return ListView.builder(
            itemCount: notifications.length,
            itemBuilder: (context, index) {
              final notification = notifications[index];
              return ListTile(
                leading: const Icon(Icons.notifications),
                title: Text(notification.message,
                    maxLines: 1, overflow: TextOverflow.ellipsis),
                subtitle: Text('Received on ${notification.timestamp}'),
                tileColor: notification.isRead
                    ? theme.colorScheme.secondary.withOpacity(0.8)
                    : theme.colorScheme.primary.withOpacity(1),
                trailing: const Icon(Icons.arrow_forward),
                onTap: () async {
                  await markAsRead(context, notification.notificationID);

                  switch (notification.type) {
                    case 'friend_request':
                      try {
                        final userDoc = await FirebaseFirestore.instance
                            .collection('users')
                            .doc(notification.senderId)
                            .get();

                        if (!userDoc.exists) {
                          debugPrint(
                              'User not found for ID: ${notification.senderId}');
                          Fluttertoast.showToast(msg: 'User not found.');
                          return;
                        }

                        final studentUser = StudentUser.fromFirestore(
                            userDoc.data()!, userDoc.id);
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (context) =>
                                SearchedProfile(user: studentUser),
                          ),
                        );
                      } catch (e) {
                        debugPrint('Error navigating to profile: $e');
                        Fluttertoast.showToast(
                            msg: 'Failed to load user profile.');
                      }
                      break;
                    case 'text_message':
                      try {
                        final chat = await ChatCollection()
                            .chatCollection
                            .where('participants', whereIn: [
                          [currentUserId, notification.senderId],
                          [notification.senderId, currentUserId]
                        ]).get();
                        if (chat.docs.isEmpty) {
                          debugPrint(
                              'Chat not found for userID: ${notification.senderId}');
                          Fluttertoast.showToast(msg: 'User not found.');
                          return;
                        }
                        final otherUserName = await StudentUsersCollection()
                            .getUsername(notification.senderId);
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (context) => ChatScreen(
                              chatId: chat.docs.first.id,
                              otherUsername: otherUserName,
                              otherUserId: notification.senderId,
                            ),
                          ),
                        );
                        NotificationModel.deleteNotification(
                            notification.notificationID);
                      } catch (e) {
                        debugPrint('Error navigating to chat: $e');
                        Fluttertoast.showToast(msg: 'Failed to load chat.');
                      }
                    // specific task navigation later ...
                    case 'task_assignment':
                      {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                              builder: (context) => MyTasksPage()),
                        );
                      }
                    default:
                      debugPrint(
                          'Unhandled notification type: ${notification.type}');
                  }
                },
                onLongPress: () {
                  showMenu(
                    context: context,
                    position: RelativeRect.fromLTRB(
                      MediaQuery.of(context).size.width * 0.8,
                      MediaQuery.of(context).size.height * 0.2,
                      1,
                      1,
                    ),
                    items: [
                      PopupMenuItem(
                        value: 'delete',
                        child: Text('Delete',
                            style: TextStyle(color: theme.colorScheme.error)),
                      ),
                    ],
                  ).then((value) async {
                    if (value == 'delete') {
                      await deleteNotification(
                          context, notification.notificationID);
                    }
                  });
                },
              );
            },
          );
        },
      ),
    );
  }
}
