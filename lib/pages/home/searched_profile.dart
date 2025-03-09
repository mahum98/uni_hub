import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:fluttertoast/fluttertoast.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:uni_hub/components/user.dart';
import 'package:uni_hub/pages/chats/chat_screen.dart';
import 'package:shimmer/shimmer.dart';
import 'package:uni_hub/components/report.dart';
import 'package:uni_hub/themes/searched_scaffold.dart';
import 'package:intl/intl.dart';
import '../../components/friendship.dart';
import '../../services/fcm.dart';

class SearchedProfile extends StatefulWidget {
  final StudentUser user;

  const SearchedProfile({Key? key, required this.user}) : super(key: key);

  @override
  _SearchedProfileState createState() => _SearchedProfileState();
}

class _SearchedProfileState extends State<SearchedProfile> {
  bool _sentRequest = false;
  bool _receivedRequest = false;
  bool _isFriend = false;
  bool _isLoading = false;

  final currentUserId = FirebaseAuth.instance.currentUser?.uid;
  final friendships = FriendshipsCollection().friendshipsCollection;
  final ReportsCollection reportsCollection = ReportsCollection();

  final TextEditingController _descriptionController = TextEditingController();

  Future<void> sendFriendRequestNotification({required status}) async {
    try {
      final receiverToken =
          await StudentUsersCollection().getFcmToken(widget.user.userID);

      final senderName =
          await StudentUsersCollection().getUsername(currentUserId!);
      await FirebaseFirestore.instance.collection('notifications').doc().set({
        'notificationID': FieldPath.documentId,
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

  Future<void> _checkFriendshipStatus() async {
    if (currentUserId == null) return;

    try {
      final snapshot = await FirebaseFirestore.instance
          .collection('friendships')
          .where('userId1', whereIn: [currentUserId, widget.user.userID]).where(
              'userId2',
              whereIn: [currentUserId, widget.user.userID]).get();

      if (snapshot.docs.isNotEmpty) {
        final doc = snapshot.docs.first.data();
        final userId1 = doc['userId1'];
        final userId2 = doc['userId2'];
        final status = doc['status'];

        setState(() {
          _sentRequest = (userId1 == currentUserId && status == 'pending');
          _receivedRequest = (userId2 == currentUserId && status == 'pending');
          _isFriend = (status == 'accepted');
        });
      } else {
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
      DocumentSnapshot userDoc = await StudentUsersCollection()
          .usersCollection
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
    setState(() => _isLoading = true);
    if (currentUserId == null) {
      Fluttertoast.showToast(
        msg: 'You must be logged in to send a friend request.',
        toastLength: Toast.LENGTH_SHORT,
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
          msg: 'Failed to find your profile. Please try again.',
          toastLength: Toast.LENGTH_SHORT,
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
        } else
          Fluttertoast.showToast(
            msg: 'Friend request already sent',
            toastLength: Toast.LENGTH_LONG,
          );
      });

      setState(() {
        _isLoading = false;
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
        backgroundColor: Theme.of(context).colorScheme.errorContainer,
      );
      setState(() => _isLoading = false);
    }
  }

  /// Remove a friend
  Future<void> _removeFriend() async {
    if (currentUserId == null) return;

    setState(() {
      _isLoading = true;
    });

    try {
      final snapshot = await friendships.where('userId1', whereIn: [
        currentUserId,
        widget.user.userID
      ]).where('userId2', whereIn: [currentUserId, widget.user.userID]).get();

      if (snapshot.docs.isNotEmpty) {
        final docId = snapshot.docs.first.id;

        await friendships.doc(docId).delete();

        setState(() {
          _isFriend = false;
          _sentRequest = false;
          _isLoading = false;
        });

        Fluttertoast.showToast(msg: "Friend removed successfully.");
      }
    } catch (e) {
      print("Error removing friend: $e");
      Fluttertoast.showToast(msg: "Failed to remove friend.");
    } finally {
      setState(() {
        _isLoading = false;
      });
    }
  }

  // Undo a pending friend request
  Future<void> _undoRequest() async {
    if (currentUserId == null) return;

    setState(() {
      _isLoading = true;
    });

    try {
      final snapshot = await friendships
          .where('userId1', isEqualTo: currentUserId)
          .where('userId2', isEqualTo: widget.user.userID)
          .where('status', isEqualTo: 'pending')
          .get();
      final notification = await FirebaseFirestore.instance
          .collection('notifications')
          .where('type', isEqualTo: 'friend_request')
          .where('senderId', isEqualTo: currentUserId)
          .where('receiverId', isEqualTo: widget.user.userID)
          .get();
      if (notification.docs.isNotEmpty) {
        final docId = notification.docs.first.id;
        await FirebaseFirestore.instance
            .collection('notifications')
            .doc(docId)
            .delete();
      }
      if (snapshot.docs.isNotEmpty) {
        final docId = snapshot.docs.first.id;
        await friendships.doc(docId).delete();

        setState(() {
          _sentRequest = false;
          _isLoading = false;
        });

        Fluttertoast.showToast(msg: "Friend request undone.");
      }
    } catch (e) {
      print("Error undoing friend request: $e");
      Fluttertoast.showToast(msg: "Failed to undo friend request.");
    } finally {
      setState(() {
        _isLoading = false;
      });
    }
  }

  /// Accept or Decline friend request
  Future<void> _handleFriendRequest(String status) async {
    if (currentUserId == null) return;
    setState(() {
      _isLoading = true;
    });
    try {
      final snapshot = await friendships.where('userId1', whereIn: [
        currentUserId,
        widget.user.userID
      ]).where('userId2', whereIn: [currentUserId, widget.user.userID]).get();

      if (snapshot.docs.isNotEmpty) {
        final docId = snapshot.docs.first.id;

        await friendships.doc(docId).update({'status': status});
        setState(() {
          _isFriend = status == 'accepted';
          _receivedRequest = false;
        });
        Fluttertoast.showToast(
          msg: 'Friend request $status',
          toastLength: Toast.LENGTH_SHORT,
        );
        if (status == 'accepted') {
          sendFriendRequestNotification(status: 'accepted');
        }
        int fc1 =
            await FriendshipsCollection().getFriendCount(widget.user.userID);
        int fc2 = await FriendshipsCollection().getFriendCount(currentUserId!);
        StudentUsersCollection()
            .usersCollection
            .doc(widget.user.userID)
            .update({'friendCount': fc1});
        StudentUsersCollection()
            .usersCollection
            .doc(currentUserId)
            .update({'friendCount': fc2});
        setState(() {
          _isLoading = false;
        });
      }
    } catch (e) {
      print("Error $status friend request: $e");
      Fluttertoast.showToast(
        msg: 'Failed to $status friend request. Please try again.',
        toastLength: Toast.LENGTH_SHORT,
        backgroundColor: Theme.of(context).colorScheme.errorContainer,
      );
    } finally {
      setState(() {
        _isLoading = false;
      });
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
    setState(() {
      _isLoading = true;
    });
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
    final un = await StudentUsersCollection().getUsername(widget.user.userID);
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => ChatScreen(
          chatId: chatRef!.id,
          otherUsername: un,
          otherUserId: userId,
        ),
      ),
    );
    setState(() {
      _isLoading = false;
    });
  }

  Future<void> _submitReport() async {
    if (currentUserId == null || !mounted) {
      Fluttertoast.showToast(
        msg: 'You must be logged in to submit a report.',
        toastLength: Toast.LENGTH_SHORT,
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
                  decoration: InputDecoration(
                    labelText: 'Description',
                    border: OutlineInputBorder(),
                  ),
                  maxLines: 5,
                  validator: (value) {
                    if (value == null || value.isEmpty) {
                      return 'Please provide a description';
                    }
                    return null;
                  },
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
                  SnackBar(content: Text('Description cannot be empty')),
                );
                return;
              }

              if (!mounted) return;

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
                  SnackBar(content: Text('Report submitted successfully')),
                );
                Navigator.pop(context);
                _descriptionController.clear();
              } catch (e) {
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text('Error submitting report: $e')),
                  );
                }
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
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final currentUserId = FirebaseAuth.instance.currentUser?.uid;
    return SearchedScaffold(
      appBar: AppBar(
        title: FutureBuilder<Map<String, dynamic>>(
          future: _fetchUserData(),
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return Row(
                children: [
                  const CircularProgressIndicator(),
                  const SizedBox(width: 8),
                  //const Text("Fetching user details..."),
                ],
              );
            }
            return Text(snapshot.data!['username'],
                style: TextStyle(fontWeight: FontWeight.bold));
          },
        ),
        // Remove leading menu, add to actions for right side
        actions: [
          PopupMenuButton<String>(
            icon: const Icon(Icons.menu), // Menu icon in top-right corner
            onSelected: (String value) {
              if (value == 'report') {
                _submitReport();
              }
            },
            itemBuilder: (BuildContext context) => <PopupMenuEntry<String>>[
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
                              radius: MediaQuery.of(context).size.width * 0.20,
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
                              color: Theme.of(context).colorScheme.secondary,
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
                      radius: MediaQuery.of(context).size.width * 0.20,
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
                    future: FriendshipsCollection()
                        .getFriendCount(widget.user.userID),
                    builder: (context, snapshot) {
                      return Text('Friends: ${snapshot.data ?? 0}');
                    },
                  ),
                  const SizedBox(height: 10),
                  Text('Groups: ${userData['clubs']?.length ?? 0}'),
                  const SizedBox(height: 20),
                  if (userData['about'] != null &&
                      userData['about']!.isNotEmpty)
                    Container(
                      padding: const EdgeInsets.all(16.0),
                      decoration: BoxDecoration(
                        color: Theme.of(context).colorScheme.secondary,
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
                  (_isFriend && widget.user.userID != currentUserId)
                      ? Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            ElevatedButton.icon(
                                icon: Icon(Icons.message),
                                onPressed: _isLoading
                                    ? null
                                    : () => navigateToChat(
                                        context, widget.user.userID),
                                label: /*_isLoading
                                    ? const CircularProgressIndicator()
                                    :*/
                                    const Text("Message")),
                            OutlinedButton(
                              onPressed: _isLoading ? null : _removeFriend,
                              child: _isLoading
                                  ? const CircularProgressIndicator()
                                  : const Text(
                                      "Remove Friend",
                                      style: TextStyle(color: Colors.red),
                                    ),
                            ),
                          ],
                        )
                      : (_sentRequest)
                          ? ElevatedButton(
                              onPressed: _isLoading ? null : _undoRequest,
                              child: _isLoading
                                  ? const CircularProgressIndicator()
                                  : const Text("Undo Request"),
                            )
                          : (_receivedRequest)
                              ? Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    ElevatedButton(
                                      onPressed: _isLoading
                                          ? null
                                          : () =>
                                              _handleFriendRequest('accepted'),
                                      child: _isLoading
                                          ? const CircularProgressIndicator()
                                          : const Text("Accept Request"),
                                    ),
                                    OutlinedButton(
                                      onPressed: _isLoading
                                          ? null
                                          : () =>
                                              _handleFriendRequest('declined'),
                                      child: _isLoading
                                          ? const CircularProgressIndicator()
                                          : const Text("Decline Request"),
                                    ),
                                  ],
                                )
                              : ElevatedButton(
                                  onPressed:
                                      _isLoading ? null : _sendFriendRequest,
                                  child: _isLoading
                                      ? const CircularProgressIndicator()
                                      : const Text("Send Friend Request"),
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
