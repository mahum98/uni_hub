import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:uni_hub/pages/searched_profile.dart';
import 'package:uni_hub/components/notification_model.dart';
import 'package:intl/intl.dart';

class NotificationsPage extends StatelessWidget {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;

  // Function to mark a notification as read
  Future<void> markNotificationAsRead(
      BuildContext context, String notificationId) async {
    try {
      await _firestore.collection('notifications').doc(notificationId).update({
        'isRead': true,
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Notification marked as read!')),
      );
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
    final String? userId = _auth.currentUser?.uid;
    final theme = Theme.of(context);
    if (userId == null) {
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
            .where('userID', isEqualTo: userId)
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
              return ListTile(
                title: Text(notification.message),
                subtitle: Text(
                  'Received on $timestamp',
                  style: theme.textTheme.bodyMedium,
                ),
                tileColor: notification.isRead
                    ? theme.colorScheme.secondary
                    : theme.colorScheme.primary,
                trailing: IconButton(
                  icon: const Icon(Icons.check),
                  onPressed: () async {
                    await markNotificationAsRead(
                        context, snapshot.data!.docs[index].id);
                  },
                ),
                onTap: () {
                  switch (notification.type) {
                    case 'friend_request':
                      navigateToProfile(context, notification.senderId);
                      break;
                    case 'event_update':
                      /* Navigator.push(
                        context,
                        MaterialPageRoute(builder: (context) => EventDetails(eventId: notification.eventId)),
                      );*/
                      break;
                    default:
                      debugPrint(
                          'Unknown notification type: ${notification.type}');
                  }
                },
              );
            },
          );
        },
      ),
    );
  }
}
