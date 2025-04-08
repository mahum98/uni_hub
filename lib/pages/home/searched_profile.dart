import 'dart:async';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:fluttertoast/fluttertoast.dart';
import 'package:intl/intl.dart';
import 'package:shimmer/shimmer.dart';
import 'package:uni_hub/components/report.dart';
import 'package:uni_hub/components/user.dart';
import 'package:uni_hub/pages/chats/chat_screen.dart';
import 'package:uni_hub/themes/searched_scaffold.dart';

import '../../components/friendship.dart';
import '../../services/fcm.dart';
import 'friends_list_page.dart';

class SearchedProfile extends StatefulWidget {
  final StudentUser user;

  const SearchedProfile({Key? key, required this.user}) : super(key: key);

  @override
  _SearchedProfileState createState() => _SearchedProfileState();
}

class _SearchedProfileState extends State<SearchedProfile> {
  late bool _sentRequest;
  late bool _receivedRequest;
  late bool _isFriend;
  bool _isLoading = false;
  int? _friendCount; // Cache friend count
  Map<String, dynamic>? _userData; // Cache user data
  String? _chatId; // Cache chat ID for faster navigation
  Timer? _debounceTimer; // For debouncing actions

  final currentUserId = FirebaseAuth.instance.currentUser?.uid;
  final friendships = FriendshipsCollection().friendshipsCollection;
  final ReportsCollection reportsCollection = ReportsCollection();
  final TextEditingController _descriptionController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _initializeData();
  }

  Future<void> _initializeData() async {
    if (currentUserId == null) return;

    setState(() => _isLoading = true);
    try {
      // Batch fetch user data, friendship status, and friend count
      final userDocFuture = StudentUsersCollection()
          .usersCollection
          .doc(widget.user.userID)
          .get();
      final friendshipSnapshotFuture = FirebaseFirestore.instance
          .collection('friendships')
          .where('userId1', whereIn: [currentUserId, widget.user.userID])
          .where('userId2', whereIn: [currentUserId, widget.user.userID])
          .limit(1) // Optimize by limiting to 1 result
          .get();
      final friendCountFuture =
          FriendshipsCollection().getFriendCount(widget.user.userID);
      final chatSnapshotFuture = FirebaseFirestore.instance
          .collection('chats')
          .where('participants', arrayContains: currentUserId)
          .get();

      final results = await Future.wait([
        userDocFuture,
        friendshipSnapshotFuture,
        friendCountFuture,
        chatSnapshotFuture,
      ]);

      // Process user data
      final userDoc = results[0] as DocumentSnapshot;
      if (!userDoc.exists) throw Exception('User not found');
      _userData = userDoc.data() as Map<String, dynamic>;

      // Process friendship status
      final friendshipSnapshot = results[1] as QuerySnapshot;
      if (friendshipSnapshot.docs.isNotEmpty) {
        final doc =
            friendshipSnapshot.docs.first.data() as Map<String, dynamic>;
        final userId1 = doc['userId1'];
        final userId2 = doc['userId2'];
        final status = doc['status'];
        _sentRequest = (userId1 == currentUserId && status == 'pending');
        _receivedRequest = (userId2 == currentUserId && status == 'pending');
        _isFriend = (status == 'accepted');
      }

      // Process friend count
      _friendCount = results[2] as int;

      // Process chat ID
      final chatSnapshot = results[3] as QuerySnapshot;
      for (var doc in chatSnapshot.docs) {
        final participants = List<String>.from(doc['participants']);
        if (participants.contains(widget.user.userID)) {
          _chatId = doc.id;
          break;
        }
      }
    } catch (e) {
      Fluttertoast.showToast(msg: "Error loading profile: $e");
    } finally {
      setState(() => _isLoading = false);
    }
  }

  Future<void> sendFriendRequestNotification({required String status}) async {
    try {
      final receiverToken =
          await StudentUsersCollection().getFcmToken(widget.user.userID);
      final senderName =
          await StudentUsersCollection().getUsername(currentUserId!);
      final notificationDocRef =
          FirebaseFirestore.instance.collection('notifications').doc();
      await notificationDocRef.set({
        'notificationID': notificationDocRef.id,
        'senderId': currentUserId,
        'receiverId': widget.user.userID,
        'type': 'friend_request',
        'timestamp': DateFormat('MMM d, yyyy, h:mm a').format(DateTime.now()),
        'message': status == 'pending'
            ? '$senderName has sent you friend request'
            : '$senderName has accepted your friend request',
        'isRead': false,
      });
      await FCMService().sendNotificationViaFCM(
        receiverToken,
        'Friend Request',
        status == 'pending'
            ? '$senderName has sent you a friend request!'
            : '$senderName has accepted your friend request!',
        {
          'type': 'friend_request',
          'senderId': currentUserId,
          'receiverId': widget.user.userID,
        },
      );
    } catch (e) {
      print('Error sending friend request notification: $e');
    }
  }

  Future<void> _sendFriendRequest() async {
    if (_debounceTimer?.isActive ?? false) return;
    _debounceTimer = Timer(const Duration(milliseconds: 500), () async {
      setState(() => _isLoading = true);
      if (currentUserId == null) {
        Fluttertoast.showToast(
          msg: 'You must be logged in to send a friend request.',
          backgroundColor: Theme.of(context).colorScheme.errorContainer,
        );
        setState(() => _isLoading = false);
        return;
      }

      try {
        final currentUserDoc = await StudentUsersCollection()
            .usersCollection
            .doc(currentUserId)
            .get();
        if (!currentUserDoc.exists) {
          Fluttertoast.showToast(
            msg: 'Failed to find your profile.',
            backgroundColor: Theme.of(context).colorScheme.errorContainer,
          );
          setState(() => _isLoading = false);
          return;
        }

        await FirebaseFirestore.instance.runTransaction((transaction) async {
          final query = await FirebaseFirestore.instance
              .collection('friendships')
              .where('userId1', isEqualTo: currentUserId)
              .where('userId2', isEqualTo: widget.user.userID)
              .get();

          if (query.docs.isEmpty) {
            final friendshipDocRef =
                FirebaseFirestore.instance.collection('friendships').doc();
            transaction.set(friendshipDocRef, {
              'userId1': currentUserId,
              'userId2': widget.user.userID,
              'status': 'pending',
              'timestamp': Timestamp.now(),
            });
            await sendFriendRequestNotification(status: 'pending');
          } else {
            Fluttertoast.showToast(msg: 'Friend request already sent');
          }
        });

        setState(() {
          _sentRequest = true;
          _isLoading = false;
        });
        Fluttertoast.showToast(msg: 'Friend request sent!');
      } catch (e) {
        Fluttertoast.showToast(
          msg: 'Failed to send friend request.',
          backgroundColor: Theme.of(context).colorScheme.errorContainer,
        );
        setState(() => _isLoading = false);
      }
    });
  }

  Future<void> _removeFriend() async {
    if (_debounceTimer?.isActive ?? false) return;
    _debounceTimer = Timer(const Duration(milliseconds: 500), () async {
      setState(() => _isLoading = true);
      try {
        final snapshot = await friendships
            .where('userId1', whereIn: [currentUserId, widget.user.userID])
            .where('userId2', whereIn: [currentUserId, widget.user.userID])
            .limit(1)
            .get();

        if (snapshot.docs.isNotEmpty) {
          await friendships.doc(snapshot.docs.first.id).delete();
          final fc1 =
              await FriendshipsCollection().getFriendCount(widget.user.userID);
          final fc2 =
              await FriendshipsCollection().getFriendCount(currentUserId!);
          await Future.wait([
            StudentUsersCollection()
                .usersCollection
                .doc(widget.user.userID)
                .update({'friendCount': fc1}),
            StudentUsersCollection()
                .usersCollection
                .doc(currentUserId)
                .update({'friendCount': fc2}),
          ]);
          setState(() {
            _isFriend = false;
            _sentRequest = false;
            _friendCount = fc1;
          });
          Fluttertoast.showToast(msg: "Friend removed successfully.");
        }
      } catch (e) {
        Fluttertoast.showToast(msg: "Failed to remove friend.");
      } finally {
        setState(() => _isLoading = false);
      }
    });
  }

  Future<void> _undoRequest() async {
    if (_debounceTimer?.isActive ?? false) return;
    _debounceTimer = Timer(const Duration(milliseconds: 500), () async {
      setState(() => _isLoading = true);
      try {
        final snapshot = await friendships
            .where('userId1', isEqualTo: currentUserId)
            .where('userId2', isEqualTo: widget.user.userID)
            .where('status', isEqualTo: 'pending')
            .limit(1)
            .get();
        final notification = await FirebaseFirestore.instance
            .collection('notifications')
            .where('type', isEqualTo: 'friend_request')
            .where('senderId', isEqualTo: currentUserId)
            .where('receiverId', isEqualTo: widget.user.userID)
            .limit(1)
            .get();

        await Future.wait([
          if (snapshot.docs.isNotEmpty)
            friendships.doc(snapshot.docs.first.id).delete(),
          if (notification.docs.isNotEmpty)
            FirebaseFirestore.instance
                .collection('notifications')
                .doc(notification.docs.first.id)
                .delete(),
        ]);

        setState(() {
          _sentRequest = false;
          _isLoading = false;
        });
        Fluttertoast.showToast(msg: "Friend request undone.");
      } catch (e) {
        Fluttertoast.showToast(msg: "Failed to undo friend request.");
      } finally {
        setState(() => _isLoading = false);
      }
    });
  }

  Future<void> _handleFriendRequest(String status) async {
    if (_debounceTimer?.isActive ?? false) return;
    _debounceTimer = Timer(const Duration(milliseconds: 500), () async {
      setState(() => _isLoading = true);
      try {
        final snapshot = await friendships
            .where('userId1', whereIn: [currentUserId, widget.user.userID])
            .where('userId2', whereIn: [currentUserId, widget.user.userID])
            .limit(1)
            .get();

        if (snapshot.docs.isNotEmpty) {
          final docId = snapshot.docs.first.id;
          await friendships.doc(docId).update({'status': status});
          if (status == 'accepted') {
            await sendFriendRequestNotification(status: 'accepted');
            final fc1 = await FriendshipsCollection()
                .getFriendCount(widget.user.userID);
            final fc2 =
                await FriendshipsCollection().getFriendCount(currentUserId!);
            await Future.wait([
              StudentUsersCollection()
                  .usersCollection
                  .doc(widget.user.userID)
                  .update({'friendCount': fc1}),
              StudentUsersCollection()
                  .usersCollection
                  .doc(currentUserId)
                  .update({'friendCount': fc2}),
            ]);
            setState(() {
              _friendCount = fc1;
            });
          }
          setState(() {
            _isFriend = status == 'accepted';
            _receivedRequest = false;
          });
          Fluttertoast.showToast(msg: 'Friend request $status');
        }
      } catch (e) {
        Fluttertoast.showToast(
          msg: 'Failed to $status friend request.',
          backgroundColor: Theme.of(context).colorScheme.errorContainer,
        );
      } finally {
        setState(() => _isLoading = false);
      }
    });
  }

  ImageProvider _getProfilePicture(String profilePicture) {
    if (profilePicture.startsWith('http')) {
      return CachedNetworkImageProvider(
        profilePicture,
        errorListener: (exception) => print('Error loading image: $exception'),
      );
    }
    return AssetImage(profilePicture);
  }

  Future<void> navigateToChat(BuildContext context, String userId) async {
    setState(() => _isLoading = true);
    try {
      String chatId = _chatId ?? await _createOrGetChat(userId);
      final un = await StudentUsersCollection().getUsername(widget.user.userID);
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (context) => ChatScreen(
            chatId: chatId,
            otherUsername: un,
            otherUserId: userId,
          ),
        ),
      );
    } catch (e) {
      Fluttertoast.showToast(msg: "Failed to open chat: $e");
    } finally {
      setState(() => _isLoading = false);
    }
  }

  Future<String> _createOrGetChat(String userId) async {
    if (_chatId != null) return _chatId!;
    final chatRef = FirebaseFirestore.instance.collection('chats').doc();
    await chatRef.set({
      'participants': [currentUserId, userId],
      'createdAt': FieldValue.serverTimestamp(),
    });
    setState(() => _chatId = chatRef.id);
    return chatRef.id;
  }

  Future<void> _submitReport() async {
    if (currentUserId == null) {
      Fluttertoast.showToast(
        msg: 'You must be logged in to submit a report.',
        backgroundColor: Theme.of(context).colorScheme.errorContainer,
      );
      return;
    }

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Report Profile',
            style: Theme.of(context).textTheme.headlineMedium),
        content: SingleChildScrollView(
          child: Form(
            key: GlobalKey<FormState>(),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextFormField(
                  controller: _descriptionController,
                  decoration: const InputDecoration(
                    labelText: 'Description',
                    border: OutlineInputBorder(),
                  ),
                  maxLines: 5,
                  validator: (value) => value == null || value.isEmpty
                      ? 'Please provide a description'
                      : null,
                ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text('Cancel',
                style: Theme.of(context)
                    .textTheme
                    .bodyMedium!
                    .copyWith(color: Colors.grey)),
          ),
          ElevatedButton(
            onPressed: () async {
              if (_descriptionController.text.trim().isEmpty) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Description cannot be empty')),
                );
                return;
              }

              try {
                final reporterName = (await FirebaseFirestore.instance
                        .collection('users')
                        .doc(currentUserId)
                        .get())
                    .data()?['username'];
                await reportsCollection.createReport(
                  reporterId: currentUserId!,
                  reporterName: reporterName,
                  targetName: widget.user.username,
                  targetType: 'user',
                  description: _descriptionController.text.trim(),
                );
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                      content: Text('Report submitted successfully')),
                );
                Navigator.pop(context);
                _descriptionController.clear();
              } catch (e) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text('Error submitting report: $e')),
                );
              }
            },
            child: Text('Submit Report',
                style: Theme.of(context).textTheme.bodyMedium),
          ),
        ],
      ),
    );
  }

  @override
  void dispose() {
    _descriptionController.dispose();
    _debounceTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SearchedScaffold(
      appBar: AppBar(
        title: Text(
          _userData?['username'] ?? widget.user.username,
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),
        actions: [
          PopupMenuButton<String>(
            icon: const Icon(Icons.menu),
            onSelected: (value) {
              if (value == 'report') _submitReport();
            },
            itemBuilder: (context) => [
              const PopupMenuItem<String>(
                value: 'report',
                child: ListTile(
                  leading: Icon(Icons.report),
                  title: Text('Report Profile'),
                ),
              ),
            ],
          ),
        ],
      ),
      body: _isLoading && _userData == null
          ? Shimmer.fromColors(
              baseColor: theme.scaffoldBackgroundColor,
              highlightColor: theme.colorScheme.primary,
              child: _buildSkeleton(context),
            )
          : _userData == null
              ? const Center(child: Text("User not found"))
              : _buildProfileContent(context),
    );
  }

  Widget _buildSkeleton(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.all(16.0),
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: CircleAvatar(
                radius: MediaQuery.of(context).size.width * 0.20,
                backgroundColor: theme.colorScheme.secondary,
              ),
            ),
            const SizedBox(height: 20),
            Center(
              child: Column(
                children: [
                  Container(width: 100, height: 24, color: Colors.white),
                  const SizedBox(height: 4),
                  Container(width: 150, height: 16, color: Colors.white),
                  const SizedBox(height: 4),
                  Container(width: 120, height: 16, color: Colors.white),
                ],
              ),
            ),
            const SizedBox(height: 20),
            Container(width: 80, height: 16, color: Colors.white),
            const SizedBox(height: 10),
            Container(width: 80, height: 16, color: Colors.white),
            const SizedBox(height: 20),
            Container(
              padding: const EdgeInsets.all(16.0),
              decoration: BoxDecoration(
                color: theme.colorScheme.secondary,
                borderRadius: BorderRadius.circular(12.0),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(width: 100, height: 18, color: Colors.white),
                  const SizedBox(height: 8),
                  Container(
                      width: double.infinity, height: 16, color: Colors.white),
                ],
              ),
            ),
            const SizedBox(height: 20),
          ],
        ),
      ),
    );
  }

  Widget _buildProfileContent(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.all(16.0),
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: CircleAvatar(
                radius: MediaQuery.of(context).size.width * 0.20,
                backgroundImage: _getProfilePicture(
                    _userData!['profilePicture'] ??
                        'assets/profile_avatars/av1.png'),
                backgroundColor: theme.colorScheme.primary,
              ),
            ),
            const SizedBox(height: 20),
            Center(
              child: Column(
                children: [
                  Text(
                    _userData!['username'],
                    style: const TextStyle(
                        fontSize: 24, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 4),
                  Text(_userData!['email'] ?? ''),
                  const SizedBox(height: 4),
                  Text('Department: ${_userData!['department'] ?? 'N/A'}'),
                ],
              ),
            ),
            const SizedBox(height: 20),
            TextButton(
                onPressed: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) =>
                          FriendsListPage(userId: widget.user.userID),
                    ),
                  );
                },
                child: Text('Friends: $_friendCount')),
            const SizedBox(height: 10),
            Text('Groups: ${_userData!['clubs']?.length ?? 0}'),
            const SizedBox(height: 20),
            if (_userData!['about'] != null && _userData!['about']!.isNotEmpty)
              Container(
                padding: const EdgeInsets.all(16.0),
                decoration: BoxDecoration(
                  color: theme.colorScheme.secondary,
                  borderRadius: BorderRadius.circular(12.0),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'About',
                      style:
                          TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 8),
                    Text(_userData!['about']),
                  ],
                ),
              ),
            const SizedBox(height: 20),
            if (_isFriend && widget.user.userID != currentUserId)
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  ElevatedButton.icon(
                    icon: const Icon(Icons.message),
                    onPressed: _isLoading
                        ? null
                        : () => navigateToChat(context, widget.user.userID),
                    label: const Text("Message"),
                  ),
                  OutlinedButton(
                    onPressed: _isLoading ? null : _removeFriend,
                    child: _isLoading
                        ? const CircularProgressIndicator()
                        : const Text("Remove Friend",
                            style: TextStyle(color: Colors.red)),
                  ),
                ],
              )
            else if (_sentRequest)
              ElevatedButton(
                onPressed: _isLoading ? null : _undoRequest,
                child: _isLoading
                    ? const CircularProgressIndicator()
                    : const Text("Undo Request"),
              )
            else if (_receivedRequest)
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  ElevatedButton(
                    onPressed: _isLoading
                        ? null
                        : () => _handleFriendRequest('accepted'),
                    child: _isLoading
                        ? const CircularProgressIndicator()
                        : const Text("Accept Request"),
                  ),
                  OutlinedButton(
                    onPressed: _isLoading
                        ? null
                        : () => _handleFriendRequest('declined'),
                    child: _isLoading
                        ? const CircularProgressIndicator()
                        : const Text("Decline Request"),
                  ),
                ],
              )
            else
              ElevatedButton(
                onPressed: _isLoading ? null : _sendFriendRequest,
                child: _isLoading
                    ? const CircularProgressIndicator()
                    : const Text("Send Friend Request"),
              ),
          ],
        ),
      ),
    );
  }
}
