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
import 'package:uni_hub/themes/theme_data.dart';

import '../../components/friendship.dart';
import '../../services/fcm.dart';

class SearchedProfile extends StatefulWidget {
  final StudentUser user;

  const SearchedProfile({Key? key, required this.user}) : super(key: key);

  @override
  _SearchedProfileState createState() => _SearchedProfileState();
}

class _SearchedProfileState extends State<SearchedProfile> {
  late Future<_ProfileData> _profileFuture;
  bool _isLoadingAction = false;
  final TextEditingController _descriptionController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _profileFuture = _loadProfileData();
  }

  Future<_ProfileData> _loadProfileData() async {
    final currentUserId = FirebaseAuth.instance.currentUser?.uid;
    if (currentUserId == null) throw 'Not logged in';

    final userDoc = FirebaseFirestore.instance
        .collection('users')
        .doc(widget.user.userID)
        .get();
    final friendships = FirebaseFirestore.instance.collection('friendships');
    final friendQuery = friendships.where('userId1', whereIn: [
      currentUserId,
      widget.user.userID
    ]).where('userId2', whereIn: [currentUserId, widget.user.userID]).get();
    final friendCount =
        FriendshipsCollection().getFriendCount(widget.user.userID);
    final chatQuery = FirebaseFirestore.instance
        .collection('chats')
        .where('participants', arrayContains: currentUserId)
        .get();

    final results =
        await Future.wait([userDoc, friendQuery, friendCount, chatQuery]);

    final userData =
        (results[0] as DocumentSnapshot).data() as Map<String, dynamic>?;
    final friendshipDocs = (results[1] as QuerySnapshot).docs;
    final int count = results[2] as int;
    final chatDocs = (results[3] as QuerySnapshot).docs;

    bool isFriend = false, sent = false, received = false;
    for (var doc in friendshipDocs) {
      final data = doc.data() as Map<String, dynamic>;
      final status = data['status'] as String;
      final u1 = data['userId1'] as String;
      final u2 = data['userId2'] as String;
      if (status == 'accepted') {
        isFriend = true;
        break;
      } else if (status == 'pending') {
        if (u1 == currentUserId) sent = true;
        if (u2 == currentUserId) received = true;
      }
    }

    String? chatId;
    for (var c in chatDocs) {
      final parts = List<String>.from(c['participants']);
      if (parts.contains(widget.user.userID)) {
        chatId = c.id;
        break;
      }
    }

    return _ProfileData(
      userData: userData ?? {},
      friendCount: count,
      isFriend: isFriend,
      sentRequest: sent,
      receivedRequest: received,
      chatId: chatId,
    );
  }

  Future<void> _performAction(Future<void> Function() action) async {
    setState(() => _isLoadingAction = true);
    try {
      await action();
      setState(() {
        _profileFuture = _loadProfileData();
      });
    } catch (_) {}
    setState(() => _isLoadingAction = false);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SearchedScaffold(
      appBar: AppBar(
        title: Text(widget.user.username,
            style: const TextStyle(fontWeight: FontWeight.bold)),
        actions: [
          PopupMenuButton(
            onSelected: (v) => v == 'report' ? _submitReport() : null,
            itemBuilder: (_) => [
              const PopupMenuItem(
                  value: 'report',
                  child: ListTile(
                      leading: Icon(Icons.report),
                      title: Text('Report Profile')))
            ],
          )
        ],
      ),
      body: FutureBuilder<_ProfileData>(
        future: _profileFuture,
        builder: (ctx, snap) {
          if (snap.connectionState != ConnectionState.done) {
            return Shimmer.fromColors(
              baseColor: theme.scaffoldBackgroundColor,
              highlightColor: theme.colorScheme.primary,
              child: const SizedBox.expand(),
            );
          }
          if (snap.hasError || snap.data == null)
            return const Center(child: Text('User not found'));
          final p = snap.data!;

          Widget actionButtons;
          if (p.isFriend) {
            actionButtons = Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                ElevatedButton.icon(
                  icon: const Icon(Icons.message),
                  onPressed: _isLoadingAction
                      ? null
                      : () => navigateToChat(context, p.chatId),
                  label: const Text('Message'),
                ),
                const SizedBox(width: 8),
                OutlinedButton(
                  onPressed: _isLoadingAction
                      ? null
                      : () => _performAction(_removeFriend),
                  child: _isLoadingAction
                      ? const CircularProgressIndicator()
                      : const Text('Remove Friend',
                          style: TextStyle(color: Colors.red)),
                )
              ],
            );
          } else if (p.sentRequest) {
            actionButtons = ElevatedButton(
              onPressed:
                  _isLoadingAction ? null : () => _performAction(_undoRequest),
              child: _isLoadingAction
                  ? const CircularProgressIndicator()
                  : const Text('Undo Request'),
            );
          } else if (p.receivedRequest) {
            actionButtons = Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                ElevatedButton(
                  onPressed: _isLoadingAction
                      ? null
                      : () => _performAction(
                          () => _handleFriendRequest('accepted')),
                  child: _isLoadingAction
                      ? const CircularProgressIndicator()
                      : const Text('Accept'),
                ),
                const SizedBox(width: 8),
                OutlinedButton(
                  onPressed: _isLoadingAction
                      ? null
                      : () => _performAction(
                          () => _handleFriendRequest('declined')),
                  child: _isLoadingAction
                      ? const CircularProgressIndicator()
                      : const Text('Decline'),
                )
              ],
            );
          } else {
            actionButtons = ElevatedButton(
              onPressed: _isLoadingAction
                  ? null
                  : () => _performAction(_sendFriendRequest),
              child: _isLoadingAction
                  ? const CircularProgressIndicator()
                  : const Text('Send Friend Request'),
            );
          }

          return SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Container(
                  width: double.infinity,
                  height: 200,
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Container(
                        width: 150,
                        height: 150,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(color: Colors.white, width: 3),
                          image: DecorationImage(
                            image: _getProfilePicture(
                                p.userData['profilePicture']),
                            fit: BoxFit.cover,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 20),
                Center(
                    child: Text(p.userData['username'],
                        style: const TextStyle(
                            fontSize: 24, fontWeight: FontWeight.bold))),
                const SizedBox(height: 4),
                Center(child: Text(p.userData['email'] ?? '')),
                const SizedBox(height: 4),
                Center(
                    child: Text(
                        'Department: ${p.userData['department'] ?? 'N/A'}')),
                const SizedBox(height: 20),
                Text('Friends: ${p.friendCount}'),
                const SizedBox(height: 10),
                Text('Groups: ${(p.userData['clubs'] as List?)?.length ?? 0}'),
                const SizedBox(height: 20),
                if ((p.userData['about'] as String?)?.isNotEmpty ?? false)
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                        color: theme.colorScheme.secondary,
                        borderRadius: BorderRadius.circular(12)),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('About',
                            style: TextStyle(
                                fontSize: 18, fontWeight: FontWeight.bold)),
                        const SizedBox(height: 8),
                        Text(p.userData['about']),
                      ],
                    ),
                  ),
                const SizedBox(height: 20),
                actionButtons,
              ],
            ),
          );
        },
      ),
    );
  }

  ImageProvider _getProfilePicture(String? path) {
    if (path?.startsWith('http') ?? false)
      return CachedNetworkImageProvider(path!);
    return AssetImage(path ?? 'assets/profile_avatars/av1.png');
  }

  // Wrapped friendship actions for _performAction
  Future<void> _sendFriendRequest() async {
    final currentUserId = FirebaseAuth.instance.currentUser!.uid;
    final username = await StudentUsersCollection().getUsername(currentUserId);
    final friendshipRef = FriendshipsCollection().friendshipsCollection.doc();
    await FirebaseFirestore.instance.runTransaction((tx) async {
      tx.set(friendshipRef, {
        'userId1': currentUserId,
        'userId2': widget.user.userID,
        'status': 'pending',
        'timestamp': Timestamp.now()
      });
      final notifRef =
          FirebaseFirestore.instance.collection('notifications').doc();
      tx.set(notifRef, {
        'notificationID': notifRef.id,
        'senderId': currentUserId,
        'receiverId': widget.user.userID,
        'type': 'friend_request',
        'timestamp': DateFormat('MMM d, yyyy, h:mm a').format(DateTime.now()),
        'message': '$username has sent you friend request',
        'isRead': false
      });
    });
    await sendFriendRequestNotification(
        senderId: currentUserId,
        receiverId: widget.user.userID,
        senderName: username);
  }

  Future<void> sendFriendRequestNotification({
    required String senderId,
    required String receiverId,
    required String senderName,
  }) async {
    try {
      final receiverToken =
          await StudentUsersCollection().getFcmToken(receiverId);

      await FCMService().sendNotificationViaFCM(
        receiverToken,
        'Friend Request',
        '$senderName has sent you a friend request!',
        {
          'type': 'friend_request',
          'senderId': senderId,
          'receiverId': receiverId,
        },
      );
    } catch (e) {
      print('Error sending friend request notification: $e');
    }
  }

  Future<void> _removeFriend() async {
    final currentUserId = FirebaseAuth.instance.currentUser!.uid;
    final snapshot = await FriendshipsCollection()
        .friendshipsCollection
        .where('userId1', whereIn: [currentUserId, widget.user.userID])
        .where('userId2', whereIn: [currentUserId, widget.user.userID])
        .limit(1)
        .get();
    if (snapshot.docs.isNotEmpty) await snapshot.docs.first.reference.delete();
  }

  Future<void> _undoRequest() async {
    final currentUserId = FirebaseAuth.instance.currentUser!.uid;
    final pending = await FriendshipsCollection()
        .friendshipsCollection
        .where('userId1', isEqualTo: currentUserId)
        .where('userId2', isEqualTo: widget.user.userID)
        .where('status', isEqualTo: 'pending')
        .limit(1)
        .get();
    if (pending.docs.isNotEmpty) await pending.docs.first.reference.delete();
    final notif = await FirebaseFirestore.instance
        .collection('notifications')
        .where('type', isEqualTo: 'friend_request')
        .where('senderId', isEqualTo: currentUserId)
        .where('receiverId', isEqualTo: widget.user.userID)
        .limit(1)
        .get();
    if (notif.docs.isNotEmpty) await notif.docs.first.reference.delete();
  }

  Future<void> _handleFriendRequest(String status) async {
    final currentUserId = FirebaseAuth.instance.currentUser!.uid;
    final snap = await FriendshipsCollection()
        .friendshipsCollection
        .where('userId1', whereIn: [currentUserId, widget.user.userID])
        .where('userId2', whereIn: [currentUserId, widget.user.userID])
        .limit(1)
        .get();
    if (snap.docs.isNotEmpty)
      await snap.docs.first.reference.update({'status': status});
  }

  Future<void> navigateToChat(BuildContext context, String? chatId) async {
    var id = chatId;
    if (id == null) {
      var doc = await FirebaseFirestore.instance.collection('chats').doc();
      doc.set({
        'participants': [
          FirebaseAuth.instance.currentUser!.uid,
          widget.user.userID
        ],
        'createdAt': FieldValue.serverTimestamp()
      });
      id = doc.id;
    }
    ;
    final un = await StudentUsersCollection().getUsername(widget.user.userID);
    Navigator.push(
        context,
        MaterialPageRoute(
            builder: (_) => ChatScreen(
                chatId: id!,
                otherUsername: un,
                otherUserId: widget.user.userID)));
  }

  Future<void> _submitReport() async {
    final currentUserId = FirebaseAuth.instance.currentUser?.uid;
    if (currentUserId == null) return;
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Report Profile'),
        content: TextFormField(
            controller: _descriptionController,
            maxLines: 5,
            decoration: const InputDecoration(labelText: 'Description')),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancel')),
          ElevatedButton(
            onPressed: () async {
              if (_descriptionController.text.trim().isEmpty) return;
              await ReportsCollection().createReport(
                reporterId: currentUserId,
                reporterName: (await FirebaseFirestore.instance
                        .collection('users')
                        .doc(currentUserId)
                        .get())
                    .data()?['username'],
                targetName: widget.user.username,
                targetType: 'user',
                description: _descriptionController.text.trim(),
              );
              Fluttertoast.showToast(
                msg: "Submitted",
                toastLength: Toast.LENGTH_SHORT,
                gravity: ToastGravity.BOTTOM,
                backgroundColor: AppColors.primary,
                textColor: AppColors.onSurface,
              );
              Navigator.pop(context);
            },
            child: const Text('Submit'),
          ),
        ],
      ),
    );
  }
}

class _ProfileData {
  final Map<String, dynamic> userData;
  final int friendCount;
  final bool isFriend, sentRequest, receivedRequest;
  final String? chatId;

  _ProfileData(
      {required this.userData,
      required this.friendCount,
      required this.isFriend,
      required this.sentRequest,
      required this.receivedRequest,
      this.chatId});
}
