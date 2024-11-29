import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:http/http.dart';
import 'package:uni_hub/components/chat.dart';
import 'package:uni_hub/components/user.dart';
import 'package:uni_hub/pages/chat_screen.dart';
import 'package:uni_hub/pages/searched_profile.dart';
import 'package:uni_hub/components/notification_model.dart';

class NotificationsPage extends StatelessWidget {
  final String? currentUserId = FirebaseAuth.instance.currentUser?.uid;

  // Mark a notification as read
  Future<void> markAsRead(BuildContext context, String notificationId) async {
    try {
      await NotificationModel.updateNotification(
          notificationId, {'isRead': true});
    } catch (e) {
      debugPrint('Error marking notification as read: $e');
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Failed to mark notification as read.')),
      );
    }
  }

  // Delete a notification
  Future<void> deleteNotification(
      BuildContext context, String notificationId) async {
    try {
      await NotificationModel.deleteNotification(notificationId);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Notification deleted.')),
      );
    } catch (e) {
      debugPrint('Error deleting notification: $e');
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Failed to delete notification.')),
      );
    }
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
      appBar: AppBar(title: const Text('Notifications')),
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
                title: Text(notification.message),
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
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(content: Text('User not found.')),
                          );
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
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                              content: Text('Failed to load user profile.')),
                        );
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
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(content: Text('User not found.')),
                          );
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
                            ),
                          ),
                        );
                        NotificationModel.deleteNotification(
                            notification.notificationID);
                      } catch (e) {
                        debugPrint('Error navigating to chat: $e');
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text('Failed to load chat.')),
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
