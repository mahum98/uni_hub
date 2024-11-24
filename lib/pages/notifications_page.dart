import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:uni_hub/pages/searched_profile.dart';
import 'package:uni_hub/components/notification_model.dart';

class NotificationsPage extends StatelessWidget {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final currentUserId = FirebaseAuth.instance.currentUser?.uid;

  // Function to mark a notification as read
  Future<void> markNotificationAsRead(
      BuildContext context, String notificationId) async {
    try {
      await _firestore.collection('notifications').doc(notificationId).update({
        'isRead': true,
      });
      /*ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Notification marked as read!')),
      );*/
    } catch (e) {
      debugPrint('Error updating notification: $e');
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Failed to update notification status.')),
      );
    }
  }

  // Navigate to the sender's profile
  void navigateToProfile(BuildContext context, String senderId) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => SearchedProfile(userId: senderId),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    if (currentUserId == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Notifications')),
        body: const Center(
          child: Text('Please log in to view notifications.'),
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Notifications')),
      body: StreamBuilder<QuerySnapshot>(
        stream: _firestore
            .collection('notifications')
            .where('receiverId', isEqualTo: currentUserId)
            .orderBy('timestamp', descending: true)
            .snapshots(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }

          if (snapshot.hasError) {
            debugPrint('Stream error: ${snapshot.error}');
            return const Center(
              child: Text('Something went wrong. Please try again later.'),
            );
          }

          if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
            return const Center(
              child: Text('No notifications available.'),
            );
          }

          final notifications = snapshot.data!.docs.map((doc) {
            final data = doc.data() as Map<String, dynamic>;
            return NotificationModel.fromMap(data);
          }).toList();

          return ListView.builder(
            itemCount: notifications.length,
            itemBuilder: (context, index) {
              final notification = notifications[index];
              final timestamp = notification.timestamp;
              final senderId = notification.senderId;
              return ListTile(
                iconColor: theme.colorScheme.onSurface,
                leading: Icon(Icons.person_add_alt_rounded),
                title: Text(notification.message),
                subtitle: Text(
                  'Received on $timestamp',
                  style: theme.textTheme.bodyMedium,
                ),
                tileColor: notification.isRead
                    ? theme.colorScheme.secondary
                    : theme.colorScheme.primary,
                trailing: const Icon(Icons.arrow_forward),
                onTap: () async {
                  switch (notification.type) {
                    case 'friend_request':
                      await markNotificationAsRead(
                          context, snapshot.data!.docs[index].id);
                      navigateToProfile(context, senderId);
                      break;
                    case 'event_update':
                      /*Navigator.push(
                        context,
                        MaterialPageRoute(
                            builder: (context) =>
                                EventDetails(eventId: notification.eventId)),
                      );*/
                      break;
                    default:
                      debugPrint(
                          'Unknown notification type: ${notification.type}');
                  }
                },
                onLongPress: () {
                  showMenu(
                    context: context,
                    position: RelativeRect.fromLTRB(
                      MediaQuery.of(context).size.width *
                          0.8, // Position near the tile
                      MediaQuery.of(context).size.height *
                          0.2, // Adjust based on the tapped ListTile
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
                      // Delete the notification
                      await FirebaseFirestore.instance
                          .collection('notifications')
                          .doc(snapshot.data!.docs[index].id)
                          .delete();
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('Notification deleted')),
                      );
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
