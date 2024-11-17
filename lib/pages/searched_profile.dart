import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:fluttertoast/fluttertoast.dart';
import 'package:firebase_auth/firebase_auth.dart';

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

  Future<Map<String, dynamic>?> _fetchUserData() async {
    try {
      DocumentSnapshot userDoc = await FirebaseFirestore.instance
          .collection('users')
          .doc(widget.userId)
          .get();
      return userDoc.exists ? userDoc.data() as Map<String, dynamic> : null;
    } catch (e) {
      print("Error fetching user data: $e");
      return null;
    }
  }

  Future<void> _checkFriendshipStatus() async {
    final currentUserId = FirebaseAuth.instance.currentUser?.uid;
    if (currentUserId == null) return;

    final snapshot = await FirebaseFirestore.instance
        .collection('friendships')
        .where('userId1', isEqualTo: currentUserId)
        .where('userId2', isEqualTo: widget.userId)
        .get();

    if (snapshot.docs.isNotEmpty) {
      final status = snapshot.docs.first['status'];
      setState(() {
        _isRequested = status == 'pending';
        _isFriend = status == 'accepted';
      });
    }
  }

  Future<void> _sendFriendRequest() async {
    final currentUserId = FirebaseAuth.instance.currentUser?.uid;
    if (currentUserId == null) return;

    // Fetch the current user's username
    final currentUserDoc = await FirebaseFirestore.instance
        .collection('users')
        .doc(currentUserId)
        .get();

    final currentUsername = currentUserDoc.data()?['username'] ?? 'Someone';

    // Add request in friendships and notifications collections
    await FirebaseFirestore.instance.runTransaction((transaction) async {
      final friendshipDocRef =
          FirebaseFirestore.instance.collection('friendships').doc();
      final notificationDocRef = FirebaseFirestore.instance
          .collection('user')
          .doc(widget.userId)
          .collection('notifications')
          .doc();

      // Set data for friendship request
      transaction.set(friendshipDocRef, {
        'userId1': currentUserId,
        'userId2': widget.userId,
        'status': 'pending',
        'timestamp': Timestamp.now(),
      });

      // Set data for notification with the username in the message
      transaction.set(notificationDocRef, {
        'type': 'friend_request',
        'message': '$currentUsername has sent you a friend request.',
        'timestamp': Timestamp.now(),
        'isRead': false,
      });
    });

    setState(() {
      _isRequested = true;
    });

    Fluttertoast.showToast(
      msg: 'Friend request sent!',
      toastLength: Toast.LENGTH_SHORT,
    );
  }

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

  Map<String, String> _getUserDetails(Map<String, dynamic> userData) {
    return {
      'profilePictureUrl': userData['profilePicture'] ?? 'assets/avatar.png',
      'username': userData['username'] ?? 'Unknown User',
      'email': userData['email'] ?? 'No email provided',
      'department': userData['department'] ?? 'Unknown Department',
      'about': userData['about'] ?? 'No information available',
    };
  }

  @override
  @override
  Widget build(BuildContext context) {
    final currentUserId = FirebaseAuth.instance.currentUser?.uid;

    return Scaffold(
      appBar: AppBar(
        elevation: 0,
        title: FutureBuilder<Map<String, dynamic>?>(
          future: _fetchUserData(),
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const CircularProgressIndicator();
            }
            if (!snapshot.hasData || snapshot.data == null) {
              return const Text("User not found");
            }
            final userData = _getUserDetails(snapshot.data!);
            return Text(userData['username']!,
                style: const TextStyle(fontWeight: FontWeight.bold));
          },
        ),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => Navigator.pop(context),
        ),
      ),
      body: FutureBuilder<Map<String, dynamic>?>(
        future: _fetchUserData(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (!snapshot.hasData || snapshot.data == null) {
            return const Center(child: Text("User not found"));
          }

          final userData = _getUserDetails(snapshot.data!);
          final profilePictureUrl = userData['profilePictureUrl']!;
          final username = userData['username']!;
          final email = userData['email']!;
          final department = userData['department']!;
          final about = userData['about']!;

          return Padding(
            padding: const EdgeInsets.all(16.0),
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(
                    child: CircleAvatar(
                      radius: MediaQuery.of(context).size.width * 0.20,
                      backgroundColor:
                          Theme.of(context).colorScheme.onSecondary,
                      backgroundImage: profilePictureUrl.startsWith('http')
                          ? NetworkImage(profilePictureUrl)
                          : AssetImage('assets/avatar.png') as ImageProvider,
                    ),
                  ),
                  const SizedBox(height: 20),
                  Center(
                    child: Column(
                      children: [
                        Text(
                          username,
                          style: TextStyle(
                              fontSize: 24,
                              fontWeight: FontWeight.bold,
                              color: Colors.grey[800]),
                        ),
                        const SizedBox(height: 4),
                        Text(email,
                            style: TextStyle(
                                fontSize: 16, color: Colors.grey[600])),
                        const SizedBox(height: 4),
                        Text('Department : $department',
                            style: TextStyle(
                                fontSize: 16, color: Colors.grey[600])),
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),
                  FutureBuilder<int>(
                    future: _getFriendsCount(),
                    builder: (context, snapshot) {
                      if (snapshot.connectionState == ConnectionState.waiting) {
                        return const Center(child: CircularProgressIndicator());
                      }
                      return Text(
                        'Friends: ${snapshot.data ?? 0}',
                        style: const TextStyle(
                            fontSize: 16, fontWeight: FontWeight.bold),
                      );
                    },
                  ),
                  const SizedBox(height: 10),
                  FutureBuilder<int>(
                    future: _getGroupsCount(),
                    builder: (context, snapshot) {
                      if (snapshot.connectionState == ConnectionState.waiting) {
                        return const Center(child: CircularProgressIndicator());
                      }
                      return Text(
                        'Groups: ${snapshot.data ?? 0}',
                        style: const TextStyle(
                            fontSize: 16, fontWeight: FontWeight.bold),
                      );
                    },
                  ),
                  const SizedBox(height: 20),
                  Container(
                    padding: const EdgeInsets.all(16.0),
                    decoration: BoxDecoration(
                      color: Theme.of(context).colorScheme.onPrimary,
                      borderRadius: BorderRadius.circular(12.0),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.grey.withOpacity(0.5),
                          spreadRadius: 1,
                          blurRadius: 4,
                          offset: const Offset(0, 2),
                        ),
                      ],
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('About',
                            style: TextStyle(
                                fontSize: 18, fontWeight: FontWeight.bold)),
                        const SizedBox(height: 8),
                        Text(about, style: const TextStyle(fontSize: 16)),
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),
                  if (!_isFriend)
                    ElevatedButton(
                      onPressed:
                          (widget.userId == currentUserId || _isRequested)
                              ? null
                              : _sendFriendRequest,
                      child: Text(
                        widget.userId == currentUserId
                            ? 'Cannot Add Yourself'
                            : _isRequested
                                ? 'Request Sent'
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
