import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:fluttertoast/fluttertoast.dart';
import 'package:intl/intl.dart';
import 'package:uni_hub/components/event.dart';
import 'package:uni_hub/components/notification_model.dart';
import 'package:uni_hub/pages/chats/chat_screen.dart';
import 'package:uni_hub/pages/chats/club_chat_screen.dart';
import 'package:uni_hub/pages/clubs/club_management_page.dart';
import 'package:uni_hub/pages/home/Reports_page.dart';
import 'package:uni_hub/pages/home/searched_profile.dart';
import 'package:uni_hub/pages/tasks/my_tasks_page.dart';

import '../../components/user.dart';
import '../events/event_page.dart';

class NotificationsPage extends StatefulWidget {
  @override
  State<NotificationsPage> createState() => NotificationsPageState();
}

class NotificationsPageState extends State<NotificationsPage> {
  final String? currentUserId = FirebaseAuth.instance.currentUser?.uid;
  final ScrollController _scrollController = ScrollController();
  List<NotificationModel> _notifications = [];
  DocumentSnapshot? _lastDoc;
  static const int _batchSize = 20;
  bool _isFetchingMore = false;
  bool _hasMore = true;

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_scrollListener);
  }

  void _scrollListener() {
    if (_scrollController.position.pixels >=
            _scrollController.position.maxScrollExtent - 200 &&
        !_isFetchingMore &&
        _hasMore) {
      _fetchMoreNotifications();
    }
  }

  Future<void> _fetchMoreNotifications() async {
    if (_isFetchingMore || !_hasMore) return;
    setState(() => _isFetchingMore = true);

    try {
      Query query = FirebaseFirestore.instance
          .collection('notifications')
          .where('receiverId', isEqualTo: currentUserId)
          .orderBy('timestamp', descending: true)
          .limit(_batchSize);

      if (_lastDoc != null) {
        query = query.startAfterDocument(_lastDoc!);
      }

      final snapshot = await query.get();
      final newDocs = snapshot.docs;

      if (newDocs.isNotEmpty) {
        final newNotifications = newDocs
            .map((doc) => NotificationModel.fromMap(
                doc.data() as Map<String, dynamic>, doc.id))
            .toList();

        setState(() {
          _notifications.addAll(newNotifications);
          _lastDoc = newDocs.last;
          _hasMore = newDocs.length == _batchSize;
        });
      } else {
        setState(() => _hasMore = false);
      }
    } catch (e) {
      debugPrint('Error fetching more notifications: $e');
      _showErrorToast('Failed to load more notifications.');
    } finally {
      setState(() => _isFetchingMore = false);
    }
  }

  Future<void> markAsRead(BuildContext context, String notificationId) async {
    try {
      await NotificationModel.updateNotification(
          notificationId, {'isRead': true});
      setState(() {
        final index = _notifications
            .indexWhere((n) => n.notificationID == notificationId);
        if (index != -1) {
          _notifications[index] = NotificationModel(
            notificationID: _notifications[index].notificationID,
            receiverId: _notifications[index].receiverId,
            senderId: _notifications[index].senderId,
            type: _notifications[index].type,
            timestamp: _notifications[index].timestamp,
            message: _notifications[index].message,
            isRead: true,
            payload: _notifications[index].payload,
          );
        }
      });
    } catch (e) {
      debugPrint('Error marking notification as read: $e');
      _showErrorToast('Failed to mark notification as read.');
    }
  }

  Future<void> deleteNotification(
      BuildContext context, String notificationId) async {
    try {
      await NotificationModel.deleteNotification(notificationId);
      setState(() {
        _notifications.removeWhere((n) => n.notificationID == notificationId);
      });
      _showToast('Notification deleted.', true);
    } catch (e) {
      debugPrint('Error deleting notification: $e');
      _showErrorToast('Failed to delete notification.');
    }
  }

  Future<void> deleteAllNotifications(BuildContext context) async {
    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text('Confirm'),
          content: const Text('Delete all notifications?'),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () async {
                try {
                  await NotificationModel.deleteAllNotifications(
                      currentUserId!);
                  setState(() {
                    _notifications.clear();
                    _lastDoc = null;
                    _hasMore = true;
                  });
                  _showToast('Notifications deleted.', true);
                } catch (e) {
                  _showErrorToast('Failed to delete notifications.');
                }
                Navigator.pop(context);
              },
              child: const Text('Yes'),
            ),
          ],
        );
      },
    );
  }

  @override
  void dispose() {
    _scrollController.removeListener(_scrollListener);
    _scrollController.dispose();
    super.dispose();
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
            onPressed: _notifications.isEmpty
                ? null
                : () => deleteAllNotifications(context),
            icon: const Icon(Icons.delete_sweep, size: 20),
            label: const Text('Clear All'),
            style: TextButton.styleFrom(foregroundColor: Colors.white),
          ),
          /*TextButton.icon(
            onPressed: () => setState(() => _fetchMoreNotifications()),
            icon: const Icon(Icons.refresh, size: 20),
            label: const Text('Refresh'),
            style: TextButton.styleFrom(foregroundColor: Colors.white),
          ),*/
        ],
      ),
      body: _notifications.isEmpty && !_isFetchingMore
          ? FutureBuilder(
              future: _fetchMoreNotifications(),
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                }
                if (_notifications.isEmpty) {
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
                          style:
                              TextStyle(fontSize: 14, color: Colors.grey[600]),
                        ),
                      ],
                    ),
                  );
                }
                return _buildNotificationList(theme);
              },
            )
          : _buildNotificationList(theme),
    );
  }

  Widget _buildNotificationList(ThemeData theme) {
    // Group notifications by day
    final Map<String, List<NotificationModel>> groupedNotifications = {};
    for (var notification in _notifications) {
      final timestamp =
          DateFormat('MMM d, yyyy, h:mm a').parse(notification.timestamp);
      final dateKey = _getDateKey(timestamp);
      groupedNotifications.putIfAbsent(dateKey, () => []).add(notification);
    }

    final sortedDates = groupedNotifications.keys.toList()
      ..sort((a, b) {
        if (a == 'Today') return -1;
        if (b == 'Today') return 1;
        if (a == 'Yesterday') return -1;
        if (b == 'Yesterday') return 1;
        final dateA = _parseDateKey(a);
        final dateB = _parseDateKey(b);
        return dateB.compareTo(dateA);
      });

    return ListView.builder(
      controller: _scrollController,
      itemCount: sortedDates.length + (_isFetchingMore ? 1 : 0),
      itemBuilder: (context, index) {
        if (index == sortedDates.length) {
          return const Padding(
            padding: EdgeInsets.all(8.0),
            child: Center(child: CircularProgressIndicator()),
          );
        }

        final dateKey = sortedDates[index];
        final notificationsForDate = groupedNotifications[dateKey]!;

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
              child: Text(
                dateKey,
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: theme.colorScheme.primary,
                ),
              ),
            ),
            ...notificationsForDate.map((notification) {
              return ListTile(
                leading: Icon(
                  _getIconForType(notification.type),
                  color: notification.isRead
                      ? Colors.grey
                      : theme.colorScheme.primary,
                ),
                title: Text(notification.message),
                subtitle: Text(
                    'Received ${_getTimeAgo(DateFormat('MMM d, yyyy, h:mm a').parse(notification.timestamp))}'),
                tileColor: notification.isRead
                    ? theme.colorScheme.secondary.withValues(alpha: 0.2)
                    : theme.colorScheme.primary.withValues(alpha: 0.6),
                trailing: const Icon(Icons.arrow_forward),
                onTap: () => _handleNotificationTap(context, notification),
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
            }).toList(),
          ],
        );
      },
    );
  }

  Future<void> _handleNotificationTap(
      BuildContext context, NotificationModel notification) async {
    await markAsRead(context, notification.notificationID);

    switch (notification.type) {
      case 'join_request':
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) => ClubManagementPage(
              clubId: notification.payload?['clubId'] ?? notification.message,
            ),
          ),
        );
      case 'event_update':
        {
          final event = await EventCollection()
              .getEventById(notification.payload!['eventId']);
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (context) => EventPage(
                event: event!,
                isAdmin: event.postedBy.compareTo(currentUserId!) == 0,
              ),
            ),
          );
        }
      case 'club_announcement':
        final clubId = notification.payload?['clubId'] as String?;
        final clubName = notification.payload?['clubName'] as String?;
        if (clubId != null && clubName != null) {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (context) => ClubChatScreen(
                chatId: clubId,
                clubName: clubName,
              ),
            ),
          );
        } else {
          _showErrorToast('Failed to load club chat.');
        }
        break;

      case 'friend_request':
        try {
          final userId = notification.senderId;
          final userDoc = await FirebaseFirestore.instance
              .collection('users')
              .doc(userId)
              .get();

          if (!userDoc.exists) {
            _showErrorToast('User not found.');
            return;
          }

          final studentUser =
              StudentUser.fromFirestore(userDoc.data()!, userDoc.id);
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (context) => SearchedProfile(user: studentUser),
            ),
          );
        } catch (e) {
          debugPrint('Error navigating to profile: $e');
          _showErrorToast('Failed to load user profile.');
        }
        break;

      case 'text_message':
        final chatId = notification.payload?['chatId'] as String?;
        final otherUserId = notification.senderId;
        final otherUsername = notification.payload?['senderName'] as String?;
        final isGroupChat =
            notification.payload?['isGroupChat'] as bool? ?? false;

        if (chatId == null || otherUsername == null) {
          _showErrorToast('Failed to load chat.');
          return;
        }

        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) => isGroupChat
                ? ClubChatScreen(
                    chatId: chatId,
                    clubName: otherUsername,
                  )
                : ChatScreen(
                    chatId: chatId,
                    otherUsername: otherUsername,
                    otherUserId: otherUserId,
                  ),
          ),
        );
        await NotificationModel.deleteNotification(notification.notificationID);
        break;

      case 'task_assignment':
        try {
          Navigator.push(
            context,
            MaterialPageRoute(builder: (context) => MyTasksPage()),
          );
        } catch (e) {
          debugPrint('Error navigating to tasks: $e');
          _showErrorToast('Failed to load tasks.');
        }
        break;

      case 'report':
        try {
          Navigator.push(
            context,
            MaterialPageRoute(
                builder: (context) => ReportsPage(userId: currentUserId!)),
          );
        } catch (e) {
          debugPrint('Failed to load reports: $e');
          _showErrorToast('Failed to load reports.');
        }
        break;

      default:
        debugPrint('Unhandled notification type: ${notification.type}');
      //  _showErrorToast('Unsupported notification type.');
    }
  }

  IconData _getIconForType(String type) {
    switch (type) {
      case 'club_announcement':
        return Icons.group;
      case 'friend_request':
        return Icons.person_add;
      case 'text_message':
        return Icons.message;
      case 'task_assignment':
        return Icons.task;
      case 'report':
        return Icons.report;
      default:
        return Icons.notifications;
    }
  }

  String _getDateKey(DateTime timestamp) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final yesterday = DateTime(now.year, now.month, now.day - 1);
    final notificationDate =
        DateTime(timestamp.year, timestamp.month, timestamp.day);

    if (notificationDate == today) return 'Today';
    if (notificationDate == yesterday) return 'Yesterday';
    return DateFormat('EEEE, MMMM d').format(timestamp);
  }

  DateTime _parseDateKey(String dateKey) {
    if (dateKey == 'Today') return DateTime.now();
    if (dateKey == 'Yesterday') {
      final now = DateTime.now();
      return DateTime(now.year, now.month, now.day - 1);
    }
    return DateFormat('EEEE, MMMM d').parse(dateKey);
  }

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

  void _showToast(String message, bool isSuccess) {
    Fluttertoast.showToast(
      msg: message,
      backgroundColor: isSuccess ? Colors.green[700] : Colors.red[700],
      textColor: Colors.white,
      toastLength: Toast.LENGTH_SHORT,
      gravity: ToastGravity.BOTTOM,
    );
  }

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
