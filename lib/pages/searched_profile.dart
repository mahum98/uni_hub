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
      if (userDoc.exists) {
        return userDoc.data() as Map<String, dynamic>;
      }
    } catch (e) {
      print("Error fetching user data: $e");
    }
    return null;
  }

  Future<void> _checkFriendshipStatus() async {
    try {
      String? currentUserId = FirebaseAuth.instance.currentUser?.uid;
      if (currentUserId == null) {
        throw Exception("No user is currently signed in.");
      }

      QuerySnapshot friendshipSnapshot = await FirebaseFirestore.instance
          .collection('friendships')
          .where('userId1', isEqualTo: currentUserId)
          .where('userId2', isEqualTo: widget.userId)
          .get();

      if (friendshipSnapshot.docs.isEmpty) {
        friendshipSnapshot = await FirebaseFirestore.instance
            .collection('friendships')
            .where('userId1', isEqualTo: widget.userId)
            .where('userId2', isEqualTo: currentUserId)
            .get();
      }

      if (friendshipSnapshot.docs.isNotEmpty) {
        String status = friendshipSnapshot.docs.first['status'];
        setState(() {
          _isRequested = status == 'pending';
          _isFriend = status == 'accepted';
        });
      }
    } catch (e) {
      print("Error checking friendship status: $e");
    }
  }

  Future<void> _sendFriendRequest() async {
    try {
      String? currentUserId = FirebaseAuth.instance.currentUser?.uid;

      if (currentUserId == null) {
        throw Exception("No user is currently signed in.");
      }

      // Add friend request in friendships collection
      await FirebaseFirestore.instance.collection('friendships').add({
        'userId1': currentUserId,
        'userId2': widget.userId,
        'status': 'pending',
        'timestamp': Timestamp.now(),
      });

      // Add notification in notifications collection
      await FirebaseFirestore.instance.collection('notifications').add({
        'userID': widget.userId,
        'type': 'request',
        'message': '$currentUserId has sent you a friend request.',
        'timestamp': Timestamp.now(),
        'isRead': false,
      });

      setState(() {
        _isRequested = true;
      });

      Fluttertoast.showToast(
        msg: 'Friend request sent!',
        toastLength: Toast.LENGTH_SHORT,
      );
    } catch (e) {
      print("Error sending friend request: $e");
      Fluttertoast.showToast(
        msg: 'Failed to send friend request',
        toastLength: Toast.LENGTH_LONG,
      );
    }
  }

  Future<int> _getFriendsCount() async {
    try {
      QuerySnapshot friendsSnapshot = await FirebaseFirestore.instance
          .collection('friendships')
          .where('userId1', isEqualTo: widget.userId)
          .where('status', isEqualTo: 'accepted')
          .get();
      QuerySnapshot friendsSnapshot2 = await FirebaseFirestore.instance
          .collection('friendships')
          .where('userId2', isEqualTo: widget.userId)
          .where('status', isEqualTo: 'accepted')
          .get();
      return friendsSnapshot.docs.length + friendsSnapshot2.docs.length;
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
    final String profilePictureUrl = userData['profilePicture'] ?? 'assets/avatar.png';
    final String username = userData['username'] ?? 'Unknown User';
    final String email = userData['email'] ?? 'No email provided';
    final String department = userData['department'] ?? 'Unknown Department';
    final String about = userData['about'] ?? 'No information available';
    return {
      'profilePictureUrl': profilePictureUrl,
      'username': username,
      'email': email,
      'department': department,
      'about': about,
    };
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        elevation: 0,
        title: FutureBuilder<Map<String, dynamic>?> (
          future: _fetchUserData(),
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const CircularProgressIndicator();
            }
            if (!snapshot.hasData || snapshot.data == null) {
              return const Text("User not found");
            }
            final userData = _getUserDetails(snapshot.data!);
            final String username = userData['username']!;
            return Text(
              username,
              style: const TextStyle(fontWeight: FontWeight.bold),
            );
          },
        ),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () {
            Navigator.pop(context);
          },
        ),
      ),
      body: FutureBuilder<Map<String, dynamic>?> (
        future: _fetchUserData(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (!snapshot.hasData || snapshot.data == null) {
            return const Center(child: Text("User not found"));
          }

          final userData = _getUserDetails(snapshot.data!);
          final String profilePictureUrl = userData['profilePictureUrl']!;
          final String username = userData['username']!;
          final String email = userData['email']!;
          final String department = userData['department']!;
          final String about = userData['about']!;

          return Padding(
            padding: const EdgeInsets.all(16.0),
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(
                    child: CircleAvatar(
                      radius: MediaQuery.of(context).size.width * 0.20,
                      backgroundColor: Theme.of(context).colorScheme.onSecondary,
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
                          style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold, color: Colors.grey[800]),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          email,
                          style: TextStyle(fontSize: 16, color: Colors.grey[600]),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Department : $department',
                          style: TextStyle(fontSize: 16, color: Colors.grey[600]),
                        ),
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
                      final friendsCount = snapshot.data ?? 0;
                      return Text(
                        'Friends: $friendsCount',
                        style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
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
                      final groupsCount = snapshot.data ?? 0;
                      return Text(
                        'Groups: $groupsCount',
                        style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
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
                          offset: Offset(0, 2),
                        ),
                      ],
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'About',
                          style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          about,
                          style: const TextStyle(fontSize: 16),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),
                  if (!_isFriend)
                    ElevatedButton(
                      onPressed: _isRequested ? null : _sendFriendRequest,
                      style: ElevatedButton.styleFrom(
                        foregroundColor: Colors.white,
                        backgroundColor: _isRequested ? Colors.grey : Theme.of(context).colorScheme.primary,
                      ),
                      child: Text(_isRequested ? 'Friend Request Sent' : 'Add Friend'),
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
