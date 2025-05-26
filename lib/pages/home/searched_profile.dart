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
import 'package:uni_hub/themes/searched_scaffold.dart';
import 'package:uni_hub/themes/theme_data.dart';

import '../../components/friendship.dart';
import '../../services/fcm.dart';
import '../chats/chat_screen.dart';

class SearchedProfile extends StatefulWidget {
  final StudentUser user;

  const SearchedProfile({Key? key, required this.user}) : super(key: key);

  @override
  _SearchedProfileState createState() => _SearchedProfileState();
}

class _SearchedProfileState extends State<SearchedProfile> {
  late Future<_ProfileData> _profileFuture;
  bool _isLoadingAction = false;
  final _descriptionController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _profileFuture = _loadProfileData();
  }

  Future<_ProfileData> _loadProfileData() async {
    final me = FirebaseAuth.instance.currentUser?.uid;
    if (me == null) throw 'Not logged in';
    final userSnap = FirebaseFirestore.instance
        .collection('users')
        .doc(widget.user.userID)
        .get();
    final friendDocs = FirebaseFirestore.instance
        .collection('friendships')
        .where('userId1', whereIn: [me, widget.user.userID]).where('userId2',
            whereIn: [me, widget.user.userID]).get();
    final friendCount =
        FriendshipsCollection().getFriendCount(widget.user.userID);
    final chatDocs = FirebaseFirestore.instance
        .collection('chats')
        .where('participants', arrayContains: me)
        .get();

    final results =
        await Future.wait([userSnap, friendDocs, friendCount, chatDocs]);
    final data =
        (results[0] as DocumentSnapshot).data() as Map<String, dynamic>? ?? {};
    final List<QueryDocumentSnapshot> fdocs =
        (results[1] as QuerySnapshot).docs;
    final int count = results[2] as int;
    final List<QueryDocumentSnapshot> cdocs =
        (results[3] as QuerySnapshot).docs;

    bool isFriend = false, sent = false, received = false;
    for (var d in fdocs) {
      final m = d.data() as Map<String, dynamic>;
      if (m['status'] == 'accepted') {
        isFriend = true;
        break;
      }
      if (m['status'] == 'pending') {
        if (m['userId1'] == me) sent = true;
        if (m['userId2'] == me) received = true;
      }
    }
    String? chatId;
    for (var c in cdocs) {
      if ((c['participants'] as List).contains(widget.user.userID)) {
        chatId = c.id;
        break;
      }
    }
    return _ProfileData(
      userData: data,
      friendCount: count,
      isFriend: isFriend,
      sentRequest: sent,
      receivedRequest: received,
      chatId: chatId,
    );
  }

  Future<void> _performAction(Future<void> Function() fn) async {
    setState(() => _isLoadingAction = true);
    try {
      await fn();
      setState(() => _profileFuture = _loadProfileData());
    } finally {
      setState(() => _isLoadingAction = false);
    }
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
              highlightColor: theme.colorScheme.primary.withOpacity(0.3),
              child: const SizedBox.expand(),
            );
          }
          if (snap.hasError || snap.data == null) {
            return const Center(child: Text('User not found'));
          }
          final p = snap.data!;

          // pick action buttons
          Widget actionButtons;
          if (p.isFriend) {
            actionButtons = Wrap(
              alignment: WrapAlignment.center,
              spacing: 12,
              children: [
                ElevatedButton.icon(
                  icon: const Icon(Icons.message),
                  label: const Text('Message'),
                  onPressed:
                      _isLoadingAction ? null : () => _gotoChat(p.chatId),
                ),
                OutlinedButton(
                  style: OutlinedButton.styleFrom(foregroundColor: Colors.red),
                  child: _isLoadingAction
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2))
                      : const Text('Remove Friend'),
                  onPressed: _isLoadingAction
                      ? null
                      : () => _performAction(_removeFriend),
                ),
              ],
            );
          } else if (p.sentRequest) {
            actionButtons = Center(
              child: ElevatedButton(
                child: _isLoadingAction
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2))
                    : const Text('Undo Request'),
                onPressed: _isLoadingAction
                    ? null
                    : () => _performAction(_undoRequest),
              ),
            );
          } else if (p.receivedRequest) {
            actionButtons =
                Wrap(alignment: WrapAlignment.center, spacing: 12, children: [
              ElevatedButton(
                child: _isLoadingAction
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2))
                    : const Text('Accept'),
                onPressed: _isLoadingAction
                    ? null
                    : () => _performAction(() => _respondRequest('accepted')),
              ),
              OutlinedButton(
                child: _isLoadingAction
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2))
                    : const Text('Decline'),
                onPressed: _isLoadingAction
                    ? null
                    : () => _performAction(() => _respondRequest('declined')),
              ),
            ]);
          } else {
            actionButtons = Center(
              child: ElevatedButton(
                child: _isLoadingAction
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2))
                    : const Text('Send Friend Request'),
                onPressed: _isLoadingAction
                    ? null
                    : () => _performAction(_sendFriendRequest),
              ),
            );
          }

          return SingleChildScrollView(
            child: Column(
              children: [
                // ────── header ──────
                Container(
                  width: double.infinity,
                  height: 200,
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [
                        theme.colorScheme.primary,
                        theme.colorScheme.secondary
                      ],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Container(
                        width: 110,
                        height: 110,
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
                      const SizedBox(height: 12),
                      Text(p.userData['username'] ?? '',
                          style: const TextStyle(
                              color: Colors.white,
                              fontSize: 22,
                              fontWeight: FontWeight.bold)),
                      const SizedBox(height: 4),
                      Text(p.userData['email'] ?? '',
                          style: const TextStyle(color: Colors.white70)),
                    ],
                  ),
                ),

                const SizedBox(height: 16),
                // ────── info cards ──────
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Row(
                    children: [
                      _StatCard(
                          label: 'Friends',
                          value: '${p.friendCount}',
                          icon: Icons.group),
                      const SizedBox(width: 12),
                      _StatCard(
                          label: 'Clubs',
                          value:
                              '${(p.userData['clubs'] as List?)?.length ?? 0}',
                          icon: Icons.event),
                    ],
                  ),
                ),

                const SizedBox(height: 16),
                if ((p.userData['about'] as String?)?.isNotEmpty ?? false)
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Card(
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12)),
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text('About',
                                  style: TextStyle(
                                      fontSize: 18,
                                      fontWeight: FontWeight.bold)),
                              const SizedBox(height: 8),
                              Text(p.userData['about']),
                            ]),
                      ),
                    ),
                  ),

                const SizedBox(height: 20),
                actionButtons,
                const SizedBox(height: 40),
              ],
            ),
          );
        },
      ),
    );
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

  void _gotoChat(String? chatId) {
    if (_isLoadingAction) return;
    navigateToChat(context, chatId);
  }

  ImageProvider _getProfilePicture(String? path) {
    if (path?.startsWith('http') ?? false) {
      return CachedNetworkImageProvider(path!);
    }
    return AssetImage(path ?? 'assets/profile_avatars/av1.png');
  }

  // ─── friendship operations ───
  Future<void> _sendFriendRequest() async {
    final me = FirebaseAuth.instance.currentUser!.uid;
    final you = widget.user.userID;
    final name = await StudentUsersCollection().getUsername(me);
    final ref = FriendshipsCollection().friendshipsCollection.doc();
    await FirebaseFirestore.instance.runTransaction((tx) async {
      tx.set(ref, {
        'userId1': me,
        'userId2': you,
        'status': 'pending',
        'timestamp': Timestamp.now(),
      });
      final n = FirebaseFirestore.instance.collection('notifications').doc();
      tx.set(n, {
        'notificationID': n.id,
        'senderId': me,
        'receiverId': you,
        'type': 'friend_request',
        'timestamp': DateFormat('MMM d, yyyy, h:mm a').format(DateTime.now()),
        'message': '$name has sent you a friend request',
        'isRead': false,
      });
    });
    await sendFriendRequestNotification(
        senderId: me, receiverId: widget.user.userID, senderName: name);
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
    final me = FirebaseAuth.instance.currentUser!.uid;
    final q = await FriendshipsCollection()
        .friendshipsCollection
        .where('userId1', whereIn: [me, widget.user.userID]).where('userId2',
            whereIn: [me, widget.user.userID]).get();
    if (q.docs.isNotEmpty) await q.docs.first.reference.delete();
  }

  Future<void> _undoRequest() async {
    final me = FirebaseAuth.instance.currentUser!.uid;
    final q = await FriendshipsCollection()
        .friendshipsCollection
        .where('userId1', isEqualTo: me)
        .where('userId2', isEqualTo: widget.user.userID)
        .where('status', isEqualTo: 'pending')
        .get();
    if (q.docs.isNotEmpty) await q.docs.first.reference.delete();
    final n = await FirebaseFirestore.instance
        .collection('notifications')
        .where('type', isEqualTo: 'friend_request')
        .where('senderId', isEqualTo: me)
        .where('receiverId', isEqualTo: widget.user.userID)
        .get();
    if (n.docs.isNotEmpty) await n.docs.first.reference.delete();
  }

  Future<void> _respondRequest(String status) async {
    final me = FirebaseAuth.instance.currentUser!.uid;
    final q = await FriendshipsCollection()
        .friendshipsCollection
        .where('userId1', whereIn: [me, widget.user.userID]).where('userId2',
            whereIn: [me, widget.user.userID]).get();
    if (q.docs.isNotEmpty)
      await q.docs.first.reference.update({'status': status});
  }

  Future<void> _submitReport() async {
    final me = FirebaseAuth.instance.currentUser?.uid;
    if (me == null) return;
    showDialog(
        context: context,
        builder: (_) => AlertDialog(
                title: const Text('Report Profile'),
                content: TextField(
                  controller: _descriptionController,
                  maxLines: 5,
                  decoration: const InputDecoration(labelText: 'Description'),
                ),
                actions: [
                  TextButton(
                      child: const Text('Cancel'),
                      onPressed: () => Navigator.pop(context)),
                  ElevatedButton(
                      child: const Text('Submit'),
                      onPressed: () async {
                        final d = _descriptionController.text.trim();
                        if (d.isEmpty) return;
                        await ReportsCollection().createReport(
                          reporterId: me,
                          reporterName: (await FirebaseFirestore.instance
                                  .collection('users')
                                  .doc(me)
                                  .get())
                              .data()?['username'],
                          targetName: widget.user.username,
                          targetType: 'user',
                          description: d,
                        );
                        Fluttertoast.showToast(
                            msg: 'Submitted',
                            backgroundColor: AppColors.primary,
                            textColor: AppColors.onSurface);
                        Navigator.pop(context);
                      }),
                ]));
  }
}

class _ProfileData {
  final Map<String, dynamic> userData;
  final int friendCount;
  final bool isFriend, sentRequest, receivedRequest;
  final String? chatId;

  _ProfileData({
    required this.userData,
    required this.friendCount,
    required this.isFriend,
    required this.sentRequest,
    required this.receivedRequest,
    this.chatId,
  });
}

/// small reusable stat card
class _StatCard extends StatelessWidget {
  final String label, value;
  final IconData icon;

  const _StatCard(
      {required this.label, required this.value, required this.icon});

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    return Expanded(
      child: Card(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        elevation: 2,
        child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 8),
            child: Column(children: [
              Icon(icon, size: 28, color: c.primary),
              const SizedBox(height: 8),
              Text(value,
                  style: const TextStyle(
                      fontSize: 20, fontWeight: FontWeight.bold)),
              const SizedBox(height: 4),
              Text(label,
                  style: TextStyle(color: c.onSurface.withOpacity(0.7))),
            ])),
      ),
    );
  }
}
