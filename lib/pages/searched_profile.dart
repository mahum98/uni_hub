import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:fluttertoast/fluttertoast.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:uni_hub/components/notification_model.dart';

import '../themes/searched_scaffold.dart';

class SearchedProfile extends StatefulWidget {
  final String userId;

  const SearchedProfile({Key? key, required this.userId}) : super(key: key);

  @override
  _SearchedProfileState createState() => _SearchedProfileState();
}

class _SearchedProfileState extends State<SearchedProfile> {
  bool _isRequested = false;
  bool _isFriend = false;

  @override
  void initState() {
    super.initState();
    _checkFriendshipStatus();
  }

  /// Fetch user data from Firestore
  Future<Map<String, dynamic>> _fetchUserData() async {
    try {
      DocumentSnapshot userDoc = await FirebaseFirestore.instance
          .collection('users')
          .doc(widget.userId)
          .get();

      if (!userDoc.exists) throw Exception('User not found');

      final userData = userDoc.data() as Map<String, dynamic>;
      return {
        'profilePicture': userData['profilePicture'] ?? 'assets/avatar.png',
        'username': userData['username'] ?? 'Unknown User',
        'email': userData['email'] ?? 'No email provided',
        'department': userData['department'] ?? 'Unknown Department',
        'interests': userData['interests'] is List
            ? userData['interests'].cast<String>()
            : [],
        'about': userData['about'] ?? 'No information available',
      };
    } catch (e) {
      print("Error fetching user data: $e");
      throw e;
    }
  }

  /// Check friendship status between current user and this profile
  Future<void> _checkFriendshipStatus() async {
    final currentUserId = FirebaseAuth.instance.currentUser?.uid;
    if (currentUserId == null) return;

    try {
      final snapshot = await FirebaseFirestore.instance
          .collection('friendships')
          .where('userId1',
              isEqualTo: widget.userId) // Request sent by this profile
          .where('userId2',
              isEqualTo: currentUserId) // Current user is the recipient
          .get();

      if (snapshot.docs.isNotEmpty) {
        final status = snapshot.docs.first['status'];
        print('Friendship status: $status');
        setState(() {
          _isRequested = status == 'pending'; // Pending friend request
          _isFriend = status == 'accepted'; // Already friends
        });
      }
    } catch (e) {
      print('Error checking friendship status: $e');
    }
  }

  /// Send a friend request
  Future<void> _sendFriendRequest() async {
    // Get the current user's ID
    final currentUserId = FirebaseAuth.instance.currentUser?.uid;
    if (currentUserId == null) {
      Fluttertoast.showToast(
        msg: 'You must be logged in to send a friend request.',
        toastLength: Toast.LENGTH_SHORT,
        backgroundColor: Colors.red,
      );
      return;
    }

    try {
      // Fetch the current user's username from the 'users' collection
      final currentUserDoc = await FirebaseFirestore.instance
          .collection('users')
          .doc(currentUserId)
          .get();

      // Ensure the user document exists
      if (!currentUserDoc.exists) {
        Fluttertoast.showToast(
          msg: 'Failed to find your profile. Please try again.',
          toastLength: Toast.LENGTH_SHORT,
          backgroundColor: Colors.red,
        );
        return;
      }

      // Extract the current user's username
      final currentUsername =
          currentUserDoc.data()?['username'] ?? 'Unknown User';
      print('Fetched username: $currentUsername'); // Debugging log

      // Create a notification model instance
      NotificationModel notification = NotificationModel(
        userId: widget.userId,
        // Recipient user ID
        senderId: currentUserId,
        // Current user ID (sender)
        type: 'friend_request',
        // Notification type
        message: '$currentUsername has sent you a friend request.',
        // Include sender's username
        timestamp: Timestamp.now().toDate().toString(),
        // Notification creation time
        isRead: false, // Mark as unread
      );

      // Use a Firestore transaction to ensure atomic operations
      await FirebaseFirestore.instance.runTransaction((transaction) async {
        // Add the friend request to the 'friendships' collection
        final friendshipDocRef =
            FirebaseFirestore.instance.collection('friendships').doc();
        transaction.set(friendshipDocRef, {
          'userId1': currentUserId, // Current user ID (sender)
          'userId2': widget.userId, // Recipient user ID
          'status': 'pending', // Request status
          'timestamp': Timestamp.now(), // Request creation time
        });

        // Add the notification to the 'notifications' collection
        final notificationDocRef =
            FirebaseFirestore.instance.collection('notifications').doc();
        transaction.set(notificationDocRef, notification.toMap());
      });

      // Update local state to reflect the friend request has been sent
      setState(() {
        _isRequested = true;
      });

      // Show success toast
      Fluttertoast.showToast(
        msg: 'Friend request sent!',
        toastLength: Toast.LENGTH_SHORT,
      );
    } catch (e) {
      // Log and handle errors
      print("Error sending friend request: $e");
      Fluttertoast.showToast(
        msg: 'Failed to send friend request. Please try again later.',
        toastLength: Toast.LENGTH_SHORT,
        backgroundColor: Colors.red,
      );
    }
  }

  Future<void> _acceptFriendRequest() async {
    final currentUserId = FirebaseAuth.instance.currentUser?.uid;
    if (currentUserId == null) return;

    try {
      // Find the friendship document
      final snapshot = await FirebaseFirestore.instance
          .collection('friendships')
          .where('userId1', isEqualTo: widget.userId) // Sender of request
          .where('userId2', isEqualTo: currentUserId) // Recipient of request
          .get();

      if (snapshot.docs.isNotEmpty) {
        final docId = snapshot.docs.first.id;

        // Update the status to 'accepted'
        await FirebaseFirestore.instance
            .collection('friendships')
            .doc(docId)
            .update({'status': 'accepted'});

        setState(() {
          _isFriend = true;
          _isRequested = false;
        });

        Fluttertoast.showToast(
          msg: 'Friend request accepted!',
          toastLength: Toast.LENGTH_SHORT,
        );
      } else {
        print('No pending friend request found.');
      }
    } catch (e) {
      print('Error accepting friend request: $e');
      Fluttertoast.showToast(
        msg: 'Failed to accept the friend request.',
        toastLength: Toast.LENGTH_SHORT,
        backgroundColor: Colors.red,
      );
    }
  }

  /// Get friends count for the user
  Future<int> _getFriendsCount() async {
    try {
      QuerySnapshot friendsSnapshot1 = await FirebaseFirestore.instance
          .collection('friendships')
          .where('userId1', isEqualTo: widget.userId)
          .where('status', isEqualTo: 'accepted')
          .get();

      QuerySnapshot friendsSnapshot2 = await FirebaseFirestore.instance
          .collection('friendships')
          .where('userId2', isEqualTo: widget.userId)
          .where('status', isEqualTo: 'accepted')
          .get();

      return friendsSnapshot1.docs.length + friendsSnapshot2.docs.length;
    } catch (e) {
      print("Error fetching friends count: $e");
      return 0;
    }
  }

  /// Get groups count for the user
  Future<int> _getGroupsCount() async {
    try {
      QuerySnapshot groupsSnapshot = await FirebaseFirestore.instance
          .collection('groups')
          .where('members', arrayContains: widget.userId)
          .get();

      return groupsSnapshot.docs.length;
    } catch (e) {
      print("Error fetching groups count: $e");
      return 0;
    }
  }

  @override
  Widget build(BuildContext context) {
    final currentUserId = FirebaseAuth.instance.currentUser?.uid;
    return SearchedScaffold(
      appBar: AppBar(
        elevation: 0,
        title: FutureBuilder<Map<String, dynamic>>(
          future: _fetchUserData(),
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const CircularProgressIndicator();
            }
            if (snapshot.hasError || !snapshot.hasData) {
              return const Text("User not found");
            }
            return Text(snapshot.data!['username'],
                style: const TextStyle(fontWeight: FontWeight.bold));
          },
        ),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => Navigator.pop(context),
        ),
      ),
      body: FutureBuilder<Map<String, dynamic>>(
        future: _fetchUserData(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError || !snapshot.hasData) {
            return const Center(child: Text("User not found"));
          }

          final userData = snapshot.data!;
          return Padding(
            padding: const EdgeInsets.all(16.0),
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(
                    child: CircleAvatar(
                      radius: MediaQuery.of(context).size.width * 0.20,
                      backgroundImage: (userData['profilePicture']
                              .toString()
                              .startsWith('http'))
                          ? NetworkImage(userData['profilePicture'])
                          : const AssetImage('assets/avatar.png')
                              as ImageProvider,
                    ),
                  ),
                  const SizedBox(height: 20),
                  Center(
                    child: Column(
                      children: [
                        Text(
                          userData['username'],
                          style: const TextStyle(
                              fontSize: 24, fontWeight: FontWeight.bold),
                        ),
                        const SizedBox(height: 4),
                        Text(userData['email']),
                        const SizedBox(height: 4),
                        Text('Department: ${userData['department']}'),
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),
                  FutureBuilder<int>(
                    future: _getFriendsCount(),
                    builder: (context, snapshot) {
                      return Text('Friends: ${snapshot.data ?? 0}');
                    },
                  ),
                  const SizedBox(height: 10),
                  FutureBuilder<int>(
                    future: _getGroupsCount(),
                    builder: (context, snapshot) {
                      return Text('Groups: ${snapshot.data ?? 0}');
                    },
                  ),
                  const SizedBox(height: 20),
                  // About Section
                  if (userData['about'] != null &&
                      userData['about']!.isNotEmpty)
                    Container(
                      padding: const EdgeInsets.all(16.0),
                      decoration: BoxDecoration(
                        color: Theme.of(context).colorScheme.secondary,
                        borderRadius: BorderRadius.circular(12.0),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withOpacity(0.5),
                            spreadRadius: 1,
                            blurRadius: 4,
                            offset: const Offset(0, 2),
                          ),
                        ],
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'About',
                            style: TextStyle(
                                fontSize: 18, fontWeight: FontWeight.bold),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            userData['about'],
                            style: const TextStyle(fontSize: 16),
                          ),
                        ],
                      ),
                    ),
                  const SizedBox(height: 20),
                  // Interests Section
                  if (userData['interests'] != null &&
                      userData['interests'].isNotEmpty)
                    Container(
                      padding: const EdgeInsets.all(16.0),
                      decoration: BoxDecoration(
                        color: Theme.of(context).colorScheme.secondary,
                        borderRadius: BorderRadius.circular(12.0),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withOpacity(0.5),
                            spreadRadius: 1,
                            blurRadius: 4,
                            offset: const Offset(0, 2),
                          ),
                        ],
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Interests',
                            style: TextStyle(
                                fontSize: 18, fontWeight: FontWeight.bold),
                          ),
                          const SizedBox(height: 8),
                          Wrap(
                            spacing: 8.0,
                            runSpacing: 4.0,
                            children:
                                userData['interests'].map<Widget>((interest) {
                              return Chip(
                                label: Text(
                                  interest,
                                  style: const TextStyle(fontSize: 14),
                                ),
                              );
                            }).toList(),
                          ),
                        ],
                      ),
                    ),
                  const SizedBox(height: 20),
                  // Friend Request Button
                  if (!_isFriend && widget.userId != currentUserId)
                    ElevatedButton(
                      onPressed: _isRequested
                          ? (_isFriend
                              ? null
                              : _acceptFriendRequest) // Accept Request if pending
                          : _sendFriendRequest, // Send Friend Request otherwise
                      child: Text(
                        _isRequested
                            ? (_isFriend
                                ? 'You are friends'
                                : 'Accept Friend Request')
                            : 'Send Friend Request',
                      ),
                    ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}
