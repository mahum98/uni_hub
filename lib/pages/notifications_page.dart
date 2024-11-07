import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

class NotificationsPage extends StatelessWidget {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;

  Future<void> updateNotificationStatus(String notificationId) async {
    // Get the current user's ID
    String userId = _auth.currentUser!.uid;

    // Update notification status to 'read' or perform any other actions as needed
    await _firestore
        .collection('user')
        .doc(userId)
        .collection('notifications')
        .doc(notificationId)
        .update({'status': 'read'});
  }

  @override
  Widget build(BuildContext context) {
    final userId = _auth.currentUser!.uid;

    return Scaffold(
      appBar: AppBar(title: const Text('Notifications')),
      body: StreamBuilder<QuerySnapshot>(
        stream: _firestore
            .collection('user')
            .doc(userId)
            .collection('notifications')
            .orderBy('timestamp', descending: true)
            .snapshots(),
        builder: (context, snapshot) {
          if (!snapshot.hasData) return const CircularProgressIndicator();

          return ListView.builder(
            itemCount: snapshot.data!.docs.length,
            itemBuilder: (context, index) {
              final notification = snapshot.data!.docs[index];
              final message = notification['message'];
              final timestamp =
                  (notification['timestamp'] as Timestamp).toDate();

              return ListTile(
                title: Text(message),
                subtitle: Text('Received on ${timestamp.toLocal()}'),
                trailing: IconButton(
                  icon: const Icon(Icons.check),
                  onPressed: () async {
                    await _firestore
                        .collection('user')
                        .doc(userId)
                        .collection('notifications')
                        .doc(notification.id)
                        .update({'status': 'read'});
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
