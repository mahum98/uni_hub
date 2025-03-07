import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:fluttertoast/fluttertoast.dart';
import 'package:uni_hub/components/chat.dart';
import 'package:uni_hub/components/user.dart';
import 'package:uni_hub/pages/chats/chat_screen.dart';
import 'package:uni_hub/pages/home/searched_profile.dart';
import 'package:uni_hub/components/notification_model.dart';
import 'package:intl/intl.dart';

import '../../authentication/login_page.dart';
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
  Future<void> deleteNotification(BuildContext context,
      String notificationId) async {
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
                  onPressed: () async =>
                  {
                    await NotificationModel.deleteAllNotifications(
                        currentUserId!)
                        .whenComplete(() =>
                        Fluttertoast.showToast(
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
                  padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 12),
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
                  Icon(Icons.error_outline, size: 56, color: theme.colorScheme.error),
                  const SizedBox(height: 16),
                  Text(
                    'Error loading notifications',
                    style: TextStyle(color: theme.colorScheme.error, fontSize: 16),
                  ),
                  const SizedBox(height: 12),
                  ElevatedButton(
                    onPressed: () {
                      // Refresh action
                    },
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
                  Icon(Icons.notifications_none, size: 80, color: Colors.grey[400]),
                  const SizedBox(height: 24),
                  Text(
                    'No notifications yet',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.w500, color: Colors.grey[800]),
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
            final timestamp = DateTime.parse(notification.timestamp);
            final now = DateTime.now();
            final today = DateTime(now.year, now.month, now.day);
            final yesterday = DateTime(now.year, now.month, now.day - 1);
            final notificationDate = DateTime(timestamp.year, timestamp.month, timestamp.day);

            String dateKey;
            if (notificationDate == today) {
              dateKey = 'Today';
            } else if (notificationDate == yesterday) {
              dateKey = 'Yesterday';
            } else {
              dateKey = DateFormat('EEEE, MMMM d').format(timestamp); // e.g. "Monday, January 3"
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
            padding: const EdgeInsets.only(top: 8, bottom: 24),
            itemCount: sortedDates.length,
            itemBuilder: (context, groupIndex) {
              final dateKey = sortedDates[groupIndex];
              final notificationsInGroup = groupedNotifications[dateKey]!;

              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                    child: Text(
                      dateKey,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: theme.colorScheme.primary,
                        letterSpacing: 0.5,
                      ),
                    ),
                  ),
                  ListView.builder(
                    physics: const NeverScrollableScrollPhysics(),
                    shrinkWrap: true,
                    itemCount: notificationsInGroup.length,
                    itemBuilder: (context, index) {
                      final notification = notificationsInGroup[index];
                      final bool isUnread = !notification.isRead;

                      // Format time (just the time for Today/Yesterday, not the full date)
                      final timestamp = DateTime.parse(notification.timestamp);
                      String timeText;

                      if (dateKey == 'Today' || dateKey == 'Yesterday') {
                        timeText = DateFormat('h:mm a').format(timestamp).toLowerCase();
                      } else {
                        timeText = DateFormat('h:mm a').format(timestamp).toLowerCase();
                      }

                      // Icon and color based on notification type
                      Widget leadingIcon;
                      Color? iconBgColor;
                      Color? iconColor;

                      switch (notification.type) {
                        case 'friend_request':
                          iconBgColor = Colors.blue[100];
                          iconColor = Colors.blue[700];
                          leadingIcon = const Icon(Icons.person_add, size: 22);
                          break;
                        case 'text_message':
                          iconBgColor = Colors.green[100];
                          iconColor = Colors.green[700];
                          leadingIcon = const Icon(Icons.chat_bubble, size: 22);
                          break;
                        default:
                          iconBgColor = Theme.of(context).colorScheme.surface;
                          iconColor = Theme.of(context).colorScheme.primary;
                          leadingIcon = const Icon(Icons.notifications, size: 22);
                      }

                      return Container(
                        margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                        decoration: BoxDecoration(
                          color: isUnread ? Colors.white : Colors.grey[50],
                          borderRadius: BorderRadius.circular(12),
                          boxShadow: isUnread
                              ? [
                            BoxShadow(
                              color: Colors.black.withOpacity(0.05),
                              blurRadius: 6,
                              offset: const Offset(0, 2),
                            )
                          ]
                              : null,
                          border: Border.all(
                            color: isUnread
                                ? Colors.grey.withOpacity(0.2)
                                : Colors.transparent,
                            width: 1,
                          ),
                        ),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(12),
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
                                break;
                              default:
                                debugPrint(
                                    'Unhandled notification type: ${notification.type}');
                            }
                          },
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Container(
                                  width: 42,
                                  height: 42,
                                  decoration: BoxDecoration(
                                    color: iconBgColor,
                                    shape: BoxShape.circle,
                                  ),
                                  child: Center(
                                    child: IconTheme(
                                      data: IconThemeData(color: iconColor),
                                      child: leadingIcon,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 16),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                        children: [
                                          Text(
                                            notification.type == 'friend_request'
                                                ? 'Friend Request'
                                                : notification.type == 'text_message'
                                                ? 'New Message'
                                                : 'Notification',
                                            style: TextStyle(
                                              fontWeight: isUnread
                                                  ? FontWeight.bold
                                                  : FontWeight.w500,
                                              fontSize: 16,
                                              color: Colors.black87,
                                            ),
                                          ),
                                          Text(
                                            timeText,
                                            style: TextStyle(
                                              color: Colors.grey[600],
                                              fontSize: 12,
                                              fontWeight: FontWeight.w500,
                                            ),
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 6),
                                      Text(
                                        notification.message,
                                        style: TextStyle(
                                          color: isUnread ? Colors.black87 : Colors.black54,
                                          height: 1.4,
                                        ),
                                      ),
                                      if (notification.type == 'friend_request')
                                        Padding(
                                          padding: const EdgeInsets.only(top: 12),
                                          child: Row(
                                            children: [
                                              OutlinedButton(
                                                onPressed: () {
                                                  // Handle friend request accept
                                                },
                                                child: const Text('Accept'),
                                                style: OutlinedButton.styleFrom(
                                                  foregroundColor: theme.colorScheme.primary,
                                                  minimumSize: const Size(80, 36),
                                                  padding: const EdgeInsets.symmetric(horizontal: 12),
                                                ),
                                              ),
                                              const SizedBox(width: 8),
                                              TextButton(
                                                onPressed: () {
                                                  // Handle friend request decline
                                                },
                                                child: const Text('Decline'),
                                                style: TextButton.styleFrom(
                                                  foregroundColor: Colors.grey[700],
                                                  minimumSize: const Size(80, 36),
                                                  padding: const EdgeInsets.symmetric(horizontal: 12),
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                    ],
                                  ),
                                ),
                                Column(
                                  children: [
                                    if (isUnread)
                                      Container(
                                        width: 10,
                                        height: 10,
                                        margin: const EdgeInsets.only(top: 8),
                                        decoration: BoxDecoration(
                                          color: theme.colorScheme.primary,
                                          shape: BoxShape.circle,
                                        ),
                                      ),
                                    const SizedBox(height: 8),
                                    IconButton(
                                      icon: const Icon(Icons.more_horiz, size: 20),
                                      onPressed: () {
                                        showModalBottomSheet(
                                          context: context,
                                          shape: const RoundedRectangleBorder(
                                            borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
                                          ),
                                          builder: (context) => Column(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              const SizedBox(height: 8),
                                              Container(
                                                width: 40,
                                                height: 4,
                                                decoration: BoxDecoration(
                                                  color: Colors.grey[300],
                                                  borderRadius: BorderRadius.circular(2),
                                                ),
                                              ),
                                              const SizedBox(height: 16),
                                              ListTile(
                                                leading: const Icon(Icons.delete_outline),
                                                title: const Text('Delete'),
                                                onTap: () async {
                                                  Navigator.pop(context);
                                                  await deleteNotification(
                                                      context, notification.notificationID);
                                                },
                                              ),
                                              if (isUnread)
                                                ListTile(
                                                  leading: const Icon(Icons.done_all),
                                                  title: const Text('Mark as read'),
                                                  onTap: () async {
                                                    Navigator.pop(context);
                                                    await markAsRead(
                                                        context, notification.notificationID);
                                                  },
                                                ),
                                              ListTile(
                                                leading: Icon(Icons.notifications_off_outlined),
                                                title: Text('Mute for 24 hours'),
                                                onTap: () {
                                                  Navigator.pop(context);
                                                  // Implement mute functionality
                                                },
                                              ),
                                              const SizedBox(height: 8),
                                            ],
                                          ),
                                        );
                                      },
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ],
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
      return '${difference.inDays} ${difference.inDays == 1
          ? 'day'
          : 'days'} ago';
    } else if (difference.inHours > 0) {
      return '${difference.inHours} ${difference.inHours == 1
          ? 'hour'
          : 'hours'} ago';
    } else if (difference.inMinutes > 0) {
      return '${difference.inMinutes} ${difference.inMinutes == 1
          ? 'minute'
          : 'minutes'} ago';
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