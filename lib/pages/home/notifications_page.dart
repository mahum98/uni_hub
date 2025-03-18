import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:fluttertoast/fluttertoast.dart';
import 'package:intl/intl.dart';
import 'package:uni_hub/components/chat.dart';
import 'package:uni_hub/components/notification_model.dart';
import 'package:uni_hub/components/user.dart';
import 'package:uni_hub/pages/chats/chat_screen.dart';
import 'package:uni_hub/pages/home/Reports_page.dart';
import 'package:uni_hub/pages/home/searched_profile.dart';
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
        appBar: AppBar(
          title: const Text('Notifications'),
          elevation: 0,
        ),
        body: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.notifications_off, size: 80, color: Colors.grey[400]),
              const SizedBox(height: 24),
              Text(
                'Sign in to view your notifications',
                style: TextStyle(fontSize: 16, color: Colors.grey[700]),
              ),
              const SizedBox(height: 16),
              ElevatedButton(
                onPressed: () {
                  // Navigate to sign in
                },
                child: const Text('Sign In'),
                style: ElevatedButton.styleFrom(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 32, vertical: 12),
                ),
              ),
            ],
          ),
        ),
      );
    }

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      appBar: AppBar(
        title: const Text('Notifications'),
        elevation: 0,
        actions: [
          TextButton.icon(
            onPressed: () async {
              await deleteAllNotifications(context);
            },
            icon: const Icon(Icons.delete_sweep, size: 20),
            label: const Text('Clear All'),
            style: TextButton.styleFrom(foregroundColor: Colors.white),
          ),
        ],
      ),
      body: StreamBuilder<List<NotificationModel>>(
        stream: NotificationModel.fetchNotifications(currentUserId!),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }

          if (snapshot.hasError) {
            debugPrint('Stream error: ${snapshot.error}');
            return Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.error_outline,
                      size: 56, color: theme.colorScheme.error),
                  const SizedBox(height: 16),
                  Text(
                    'Error loading notifications',
                    style:
                        TextStyle(color: theme.colorScheme.error, fontSize: 16),
                  ),
                  const SizedBox(height: 12),
                  ElevatedButton(
                    onPressed: () => setState(() {}), // refresh
                    child: const Text('Retry'),
                  ),
                ],
              ),
            );
          }

          final notifications = snapshot.data;

          if (notifications == null || notifications.isEmpty) {
            return Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.notifications_none,
                      size: 80, color: Colors.grey[400]),
                  const SizedBox(height: 24),
                  Text(
                    'No notifications yet',
                    style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w500,
                        color: Colors.grey[800]),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'We\'ll notify you when something happens',
                    style: TextStyle(fontSize: 14, color: Colors.grey[600]),
                  ),
                ],
              ),
            );
          }

          // Group notifications by day
          final Map<String, List<NotificationModel>> groupedNotifications = {};

          for (var notification in notifications) {
            final timestamp =
                DateFormat('MMM d, yyyy, h:mm a').parse(notification.timestamp);
            final now = DateTime.now();
            final today = DateTime(now.year, now.month, now.day);
            final yesterday = DateTime(now.year, now.month, now.day - 1);
            final notificationDate =
                DateTime(timestamp.year, timestamp.month, timestamp.day);

            String dateKey;
            if (notificationDate == today) {
              dateKey = 'Today';
            } else if (notificationDate == yesterday) {
              dateKey = 'Yesterday';
            } else {
              dateKey = DateFormat('EEEE, MMMM d')
                  .format(timestamp); // e.g. "Monday, January 3"
            }

            if (!groupedNotifications.containsKey(dateKey)) {
              groupedNotifications[dateKey] = [];
            }

            groupedNotifications[dateKey]!.add(notification);
          }

          // Sort groups by date (most recent first)
          final sortedDates = groupedNotifications.keys.toList()
            ..sort((a, b) {
              if (a == 'Today') return -1;
              if (b == 'Today') return 1;
              if (a == 'Yesterday') return -1;
              if (b == 'Yesterday') return 1;
              // Compare dates as strings (not ideal but works for this format)
              return b.compareTo(a);
            });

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
                        final appManager = await FirebaseFirestore.instance
                            .collection('appManagers')
                            .where(FieldPath.documentId,
                                isEqualTo: notification.senderId)
                            .get();
                        final otherUserName = appManager.docs.isEmpty
                            ? await StudentUsersCollection()
                                .getUsername(notification.senderId)
                            : appManager.docs.first.data()['managerName'] ??
                                'App Manager';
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
                    // specific task navigation later (we need to fetch notifications as map for that)
                    case 'task_assignment':
                      try {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                              builder: (context) => MyTasksPage()),
                        );
                      } catch (e) {
                        debugPrint('error navigating to tasks: $e');
                      }
                    case 'report':
                      try {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                              builder: (context) =>
                                  ReportsPage(userId: currentUserId!)),
                        );
                      } catch (e) {
                        debugPrint('failed to load reports: $e');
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

// Show a customized toast message
  void _showToast(String message, bool isSuccess) {
    Fluttertoast.showToast(
      msg: message,
      backgroundColor: isSuccess ? Colors.green[700] : Colors.red[700],
      textColor: Colors.white,
      toastLength: Toast.LENGTH_SHORT,
      gravity: ToastGravity.BOTTOM,
    );
  }

// Helper method to format timestamp
  String _getTimeAgo(DateTime dateTime) {
    final difference = DateTime.now().difference(dateTime);

    if (difference.inDays > 7) {
      return DateFormat('MMM d, yyyy').format(dateTime);
    } else if (difference.inDays > 0) {
      return '${difference.inDays} ${difference.inDays == 1 ? 'day' : 'days'} ago';
    } else if (difference.inHours > 0) {
      return '${difference.inHours} ${difference.inHours == 1 ? 'hour' : 'hours'} ago';
    } else if (difference.inMinutes > 0) {
      return '${difference.inMinutes} ${difference.inMinutes == 1 ? 'minute' : 'minutes'} ago';
    } else {
      return 'Just now';
    }
  }

// Show toast message
  void _showErrorToast(String message) {
    Fluttertoast.showToast(
      msg: message,
      backgroundColor: Colors.red[700],
      textColor: Colors.white,
      toastLength: Toast.LENGTH_SHORT,
      gravity: ToastGravity.BOTTOM,
    );
  }
}
