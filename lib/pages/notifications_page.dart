import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

class NotificationsPage extends StatelessWidget {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;

  // Function to update the notification status
  Future<void> updateNotificationStatus(
      BuildContext context, String notificationId) async {
    try {
      // Update the notification status to 'isRead: true'
      await _firestore
          .collection('notifications')
          .doc(notificationId)
          .update({'isRead': true});

      // Show confirmation SnackBar
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Notification marked as read!')),
      );
    } catch (e) {
      debugPrint('Failed to update notification: $e');
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error: $e')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final String? userId = _auth.currentUser?.uid;

    // Check if the user is logged in
    if (userId == null) {
      return Scaffold(
        appBar: AppBar(
          title: const Text('Notifications'),
        ),
        body: const Center(
          child: Text('Please log in to view notifications.'),
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('Notifications'),
      ),
      body: StreamBuilder<QuerySnapshot>(
        stream: _firestore
            .collection('notifications') // Access the notifications collection
            .where('userID', isEqualTo: userId) // Filter by logged-in user's ID
            .snapshots(),
        builder: (context, snapshot) {
          // Handle loading state
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }

          // Handle errors in the snapshot
          if (snapshot.hasError) {
            debugPrint('Error fetching notifications: ${snapshot.error}');
            return Center(child: Text('Error: ${snapshot.error}'));
          }

          // Check if no notifications are available
          if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
            return const Center(
              child: Text('No notifications available.'),
            );
          }

          // Build the list of notifications
          return ListView.builder(
            itemCount: snapshot.data!.docs.length,
            itemBuilder: (context, index) {
              final notification = snapshot.data!.docs[index];
              final Map<String, dynamic>? data =
              notification.data() as Map<String, dynamic>?;

              // Handle null notification data
              if (data == null) {
                debugPrint('Notification at index $index has null data.');
                return const SizedBox.shrink();
              }

              final String message = data['message'] ?? 'No message available';
              final bool isRead = data['isRead'] ?? false;

              return ListTile(
                title: Text(message),
                tileColor:
                isRead ? Colors.grey[200] : Colors.white, // Read/unread color
                trailing: IconButton(
                  icon: const Icon(Icons.check), // Mark as read icon
                  onPressed: () async {
                    await updateNotificationStatus(context, notification.id);
                  },
                ),
              );
            },
          );
        },
      ),
    );
  }
}
