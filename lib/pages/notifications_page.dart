import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:uni_hub/pages/searched_profile.dart';

class NotificationsPage extends StatelessWidget {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;

  // Function to update the notification status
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
        SnackBar(content: Text('Error: $e')),
      );
    }
  }

  // Function to navigate to the profile page
  void navigateToProfile(BuildContext context, String userId) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => SearchedProfile(userId: userId),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final String? userId = _auth.currentUser?.uid;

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
            .where('userId', isEqualTo: userId)
            .snapshots(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }

          if (snapshot.hasError) {
            debugPrint('Stream error: ${snapshot.error}');
            return Center(child: Text('Error: ${snapshot.error}'));
          }

          if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
            return const Center(
              child: Text('No notifications available.'),
            );
          }

          final notifications = snapshot.data!.docs;

          return ListView.builder(
            itemCount: notifications.length,
            itemBuilder: (context, index) {
              final notification = notifications[index];
              final data = notification.data() as Map<String, dynamic>;
              final String message = data['message'] ?? 'No message available';
              final bool isRead = data['isRead'] ?? false;
              final String type = data['type'] ?? 'general';
              final String senderId = data['userId'] ?? '';

              return ListTile(
                title: Text(message),
                tileColor: isRead ? Colors.grey[200] : Colors.white,
                trailing: IconButton(
                  icon: const Icon(Icons.check),
                  onPressed: () async {
                    await markNotificationAsRead(context, notification.id);
                  },
                ),
                onTap: () {
                  if (type == 'friend_request') {
                    navigateToProfile(context, senderId);
                  } else {
                    debugPrint('No specific action for notification type: $type');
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
