import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import 'package:fluttertoast/fluttertoast.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:uni_hub/components/user.dart';
import 'package:uni_hub/pages/chat_screen.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

import 'package:shimmer/shimmer.dart';
import '../services/fcm.dart';
import '../themes/searched_scaffold.dart';
import 'package:intl/intl.dart';

class SearchedProfile extends StatefulWidget {
  final StudentUser user; // Accept the user object

  const SearchedProfile({Key? key, required this.user}) : super(key: key);


  @override
  _SearchedProfileState createState() => _SearchedProfileState();
}

class _SearchedProfileState extends State<SearchedProfile> {
  bool _sentRequest = false;
  bool _receivedRequest = false;
  bool _isFriend = false;
  final currentUserId = FirebaseAuth.instance.currentUser?.uid;

  Future<void> sendFriendRequestNotification({
    required String senderId,
    required String receiverId,
    required String senderName,
  }) async {
    try {
      // Fetch the receiver's FCM token from Firestore
      final receiverSnapshot = await FirebaseFirestore.instance
          .collection('users')
          .doc(receiverId)
          .get();

      if (!receiverSnapshot.exists) {
        print('Receiver not found');
        return;
      }

      final receiverToken = receiverSnapshot.data()?['fcmToken'];

      if (receiverToken == null || receiverToken.isEmpty) {
        print('Receiver FCM token not found');
        return;
      }

      // Send notification
      await FCMService.sendNotification(
        receiverToken: receiverToken,
        title: 'Friend Request',
        body: '$senderName has sent you a friend request!',
        data: {
          'type': 'friend_request',
          'senderId': senderId,
          'receiverId': receiverId,
        },
      );
    } catch (e) {
      print('Error sending friend request notification: $e');
    }
  }

  Future<void> _checkFriendshipStatus() async {
    if (currentUserId == null) return;

    try {
      final snapshot = await FirebaseFirestore.instance
          .collection('friendships')
          .where('userId1', whereIn: [currentUserId, widget.user.userID]).where(
          'userId2',
          whereIn: [currentUserId,widget.user.userID]).get();

      if (snapshot.docs.isNotEmpty) {
        final doc = snapshot.docs.first.data();
        final userId1 = doc['userId1'];
        final userId2 = doc['userId2'];
        final status = doc['status'];

        setState(() {
          // Determine who sent the request
          _sentRequest = (userId1 == currentUserId && status == 'pending');
          _receivedRequest = (userId2 == currentUserId && status == 'pending');
          _isFriend = (status == 'accepted');
        });
      } else {
        // No friendship record found
        setState(() {
          _sentRequest = false;
          _receivedRequest = false;
          _isFriend = false;
        });
      }
    } catch (e) {
      print('Error checking friendship status: $e');
    }
  }

  @override
  void initState() {
    _checkFriendshipStatus();
    super.initState();
  }

  /// Fetch user data from Firestore
  Future<Map<String, dynamic>> _fetchUserData() async {
    try {
      DocumentSnapshot userDoc = await FirebaseFirestore.instance
          .collection('users')
          .doc(widget.user.userID)
          .get();

      if (!userDoc.exists) throw Exception('User not found');

      return userDoc.data() as Map<String, dynamic>;
    } catch (e) {
      print("Error fetching user data: $e");
      throw e;
    }
  }

  /// Send a friend request
  Future<void> _sendFriendRequest() async {
    if (currentUserId == null) {
      Fluttertoast.showToast(
        msg: 'You must be logged in to send a friend request.',
        toastLength: Toast.LENGTH_SHORT,
        backgroundColor: Theme
            .of(context)
            .colorScheme
            .errorContainer,
      );
      return;
    }
    try {
      final currentUserDoc =
      await StudentUsersCollection().usersCollection.doc(currentUserId).get();
      if (!currentUserDoc.exists) {
        Fluttertoast.showToast(
          msg: 'Failed to find your profile. Please try again.',
          toastLength: Toast.LENGTH_SHORT,
          backgroundColor: Theme
              .of(context)
              .colorScheme
              .errorContainer,
        );
        return;
      }
      final currentUsername =
      await StudentUsersCollection().getUsername(currentUserId!);

      await FirebaseFirestore.instance.runTransaction((transaction) async {
        final friendshipDocRef =
        FirebaseFirestore.instance.collection('friendships').doc();
        transaction.set(friendshipDocRef, {
          'userId1': currentUserId,
          'userId2': widget.user.userID,
          'status': 'pending',
          'timestamp': Timestamp.now(),
        });
        final notificationDocRef =
        FirebaseFirestore.instance.collection('notifications').doc();
        transaction.set(notificationDocRef, {
          'notificationID': notificationDocRef.id,
          'senderId': currentUserId,
          'receiverId': widget.user.userID,
          'type': 'friend_request',
          'timestamp': DateFormat('MMM d, yyyy, h:mm a')
              .format(Timestamp.now().toDate()),
          'message': '$currentUsername has sent you friend request',
          'isRead': false,
        });
        await sendFriendRequestNotification(
          senderId: currentUserId ?? '',
          receiverId: widget.user.userID,
          senderName: await currentUsername,
        );
      });
      setState(() {
        _sentRequest = true;
      });

      Fluttertoast.showToast(
        msg: 'Friend request sent!',
        toastLength: Toast.LENGTH_SHORT,
      );
    } catch (e) {
      print("Error sending friend request: $e");
      Fluttertoast.showToast(
        msg: 'Failed to send friend request. Please try again later.',
        toastLength: Toast.LENGTH_SHORT,
        backgroundColor: Theme
            .of(context)
            .colorScheme
            .errorContainer,
      );
    }
  }

  Future<void> _acceptFriendRequest() async {
    if (currentUserId == null) return;
    try {
      final snapshot = await FirebaseFirestore.instance
          .collection('friendships')
          .where('userId1', whereIn: [currentUserId,widget.user.userID]).where(
          'userId2',
          whereIn: [currentUserId, widget.user.userID]).get();

      if (snapshot.docs.isNotEmpty) {
        final docId = snapshot.docs.first.id;

        await FirebaseFirestore.instance
            .collection('friendships')
            .doc(docId)
            .update({'status': 'accepted'});

        setState(() {
          _isFriend = true; // Update state
        });

        Fluttertoast.showToast(
          msg: 'Friend request accepted!',
          toastLength: Toast.LENGTH_SHORT,
        );
      }
    } catch (e) {
      print("Error accepting friend request: $e");
      Fluttertoast.showToast(
        msg: 'Failed to accept friend request. Please try again.',
        toastLength: Toast.LENGTH_SHORT,
        backgroundColor: Theme
            .of(context)
            .colorScheme
            .errorContainer,
      );
    }
  }

  /// Get friends count for the user
  Future<int> _getFriendsCount() async {
    try {
      QuerySnapshot friendsSnapshot1 = await FirebaseFirestore.instance
          .collection('friendships')
          .where('userId1', isEqualTo: widget.user.userID)
          .where('status', isEqualTo: 'accepted')
          .get();

      QuerySnapshot friendsSnapshot2 = await FirebaseFirestore.instance
          .collection('friendships')
          .where('userId2', isEqualTo:widget.user.userID)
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
          .where('members', arrayContains: widget.user.userID)
          .get();

      return groupsSnapshot.docs.length;
    } catch (e) {
      print("Error fetching groups count: $e");
      return 0;
    }
  }

  /// Helper method to determine whether the profile picture is a URL or an asset path
  ImageProvider _getProfilePicture(String profilePicture) {
    if (profilePicture.startsWith('http')) {
      return CachedNetworkImageProvider(profilePicture);
    } else {
      return AssetImage(profilePicture);
    }
  }

  Future<void> navigateToChat(BuildContext context, String userId) async {
    final querySnapshot = await FirebaseFirestore.instance
        .collection('chats')
        .where('participants', arrayContains: currentUserId)
        .get();

    DocumentReference? chatRef;

    // Check if a chat exists with the specified participants
    for (var doc in querySnapshot.docs) {
      final participants = List<String>.from(doc['participants']);
      if (participants.contains(userId)) {
        chatRef = doc.reference;
        break;
      }
    }

    // If no chat exists, create a new one
    if (chatRef == null) {
      chatRef = FirebaseFirestore.instance.collection('chats').doc();
      await chatRef.set({
        'participants': [currentUserId, userId],
        'createdAt': FieldValue.serverTimestamp(),
      });
    }

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) =>
            ChatScreen(
              chatId: chatRef!.id,
              otherUsername: '',
            ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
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
            return Shimmer.fromColors(
                baseColor: theme.scaffoldBackgroundColor,
                highlightColor: theme.colorScheme.primary,
                child: Padding(
                    padding: const EdgeInsets.all(16.0),
                    child: SingleChildScrollView(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Center(
                            child: CircleAvatar(
                              radius: MediaQuery
                                  .of(context)
                                  .size
                                  .width * 0.20,
                              backgroundColor: theme.colorScheme.secondary,
                            ),
                          ),
                          const SizedBox(height: 20),
                          Center(
                            child: Column(
                              children: [
                                Text(
                                  '',
                                  style: const TextStyle(
                                      fontSize: 24,
                                      fontWeight: FontWeight.bold),
                                ),
                                const SizedBox(height: 4),
                                Text(''),
                                const SizedBox(height: 4),
                                Text(''),
                              ],
                            ),
                          ),
                          const SizedBox(height: 20),
                          Text(''),
                          const SizedBox(height: 10),
                          Text(''),
                          const SizedBox(height: 20),
                          Container(
                            padding: const EdgeInsets.all(16.0),
                            decoration: BoxDecoration(
                              color: Theme
                                  .of(context)
                                  .colorScheme
                                  .secondary,
                              borderRadius: BorderRadius.circular(12.0),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text(
                                  '',
                                  style: TextStyle(
                                      fontSize: 18,
                                      fontWeight: FontWeight.bold),
                                ),
                                const SizedBox(height: 8),
                                Text(''),
                              ],
                            ),
                          ),
                          const SizedBox(height: 20),
                        ],
                      ),
                    )));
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
                      radius: MediaQuery
                          .of(context)
                          .size
                          .width * 0.20,
                      backgroundImage: _getProfilePicture(
                          userData['profilePicture'] ??
                              'assets/profile_avatars/av1.png'),
                      backgroundColor: theme.colorScheme.primary,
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
                  if (userData['about'] != null &&
                      userData['about']!.isNotEmpty)
                    Container(
                      padding: const EdgeInsets.all(16.0),
                      decoration: BoxDecoration(
                        color: Theme
                            .of(context)
                            .colorScheme
                            .secondary,
                        borderRadius: BorderRadius.circular(12.0),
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
                          Text(userData['about']),
                        ],
                      ),
                    ),
                  const SizedBox(height: 20),
                  (!_isFriend && widget.user.userID != currentUserId)
                      ? _receivedRequest
                      ? ElevatedButton(
                      onPressed: _acceptFriendRequest,
                      child: Text('Accept Friend Request'))
                      : _sentRequest
                      ? ElevatedButton(
                      onPressed: null, child: Text('Request Sent'))
                      : ElevatedButton(
                      onPressed: _sendFriendRequest,
                      child: Text('Send Friend Request'))
                      : ElevatedButton(
                      onPressed: () async {
                        await navigateToChat(context, widget.user.userID);
                      },
                      child: Text('Message'))
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}