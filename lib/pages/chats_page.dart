import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:async/async.dart';
import '../themes/chat_page_scaffold.dart';
import '../themes/custom_scaffold.dart';
import 'chat_screen.dart';

class ChatsPage extends StatelessWidget {
  final String currentUserId = FirebaseAuth.instance.currentUser!.uid;

  @override
  Widget build(BuildContext context) {
    return ChatPageScaffold(
      appBar: AppBar(
        title: const Text('My Chats'),
        actions: [
          IconButton(
            icon: const Icon(Icons.chat),
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(
                builder: (context) =>
                    StartNewChatScreen(currentUserId: currentUserId),
              ),
            ),
          ),
        ],
      ),
      body: StreamBuilder<QuerySnapshot>(
        stream: FirebaseFirestore.instance
            .collection('chats')
            .where('participants', arrayContains: currentUserId)
            .snapshots(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
            return const Center(child: Text('No conversations found.'));
          }

          final chats = snapshot.data!.docs;

          // Collect user IDs for batch fetching
          final userIds = chats
              .expand((chat) => List<String>.from(chat['participants']))
              .toSet()
              .where((id) => id != currentUserId)
              .toList();

          return FutureBuilder<QuerySnapshot>(
            future: FirebaseFirestore.instance
                .collection('users')
                .where(FieldPath.documentId, whereIn: userIds)
                .get(),
            builder: (context, userSnapshot) {
              if (!userSnapshot.hasData) {
                return const Center(child: CircularProgressIndicator());
              }

              final userMap = {
                for (var doc in userSnapshot.data!.docs) doc.id: doc
              };

              return ListView.builder(
                itemCount: chats.length,
                itemBuilder: (context, index) {
                  final chat = chats[index];
                  final participants = List<String>.from(chat['participants']);
                  final otherUserId =
                      participants.firstWhere((id) => id != currentUserId);

                  final otherUserData = userMap[otherUserId];
                  if (otherUserData == null) return const SizedBox.shrink();

                  final otherUserName =
                      otherUserData['username'] ?? 'Unknown User';
                  final otherUserProfile =
                      otherUserData['profilePicture'] ?? '';

                  return ListTile(
                    leading: CircleAvatar(
                      backgroundImage: otherUserProfile.isNotEmpty
                          ? AssetImage(otherUserProfile)
                          : null,
                      child: otherUserProfile.isEmpty
                          ? const Icon(Icons.person)
                          : null,
                    ),
                    title: Text(otherUserName),
                    subtitle: FutureBuilder<QuerySnapshot>(
                      future: FirebaseFirestore.instance
                          .collection('chats')
                          .doc(chat.id)
                          .collection('messages')
                          .orderBy('timestamp', descending: true)
                          .limit(1)
                          .get(),
                      builder: (context, messageSnapshot) {
                        if (!messageSnapshot.hasData ||
                            messageSnapshot.data!.docs.isEmpty) {
                          return const Text('No messages yet');
                        }

                        final lastMessage =
                            messageSnapshot.data!.docs.first['text'] ?? '';
                        return Text(
                          lastMessage,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        );
                      },
                    ),
                    onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (context) => ChatScreen(
                          chatId: chat.id,
                          otherUsername: otherUserName,
                        ),
                      ),
                    ),
                  );
                },
              );
            },
          );
        },
      ),
    );
  }
}

Stream<List<QueryDocumentSnapshot>> getFriendships(String currentUserId) {
  final userId1Stream = FirebaseFirestore.instance
      .collection('friendships')
      .where('userId1', isEqualTo: currentUserId)
      .where('status', isEqualTo: 'accepted')
      .snapshots();

  final userId2Stream = FirebaseFirestore.instance
      .collection('friendships')
      .where('userId2', isEqualTo: currentUserId)
      .where('status', isEqualTo: 'accepted')
      .snapshots();

  // Combine both streams
  return StreamGroup.merge([userId1Stream, userId2Stream]).map((snapshots) {
    final docs = <QueryDocumentSnapshot>[];
    for (var snapshot in snapshots as Iterable) {
      docs.addAll(snapshot.docs);
    }
    return docs;
  });
}

class StartNewChatScreen extends StatelessWidget {
  final String currentUserId;

  const StartNewChatScreen({required this.currentUserId, Key? key})
      : super(key: key);

  Future<List<DocumentSnapshot>> _fetchFriends() async {
    // Get friend references from the 'friendships' collection
    final friendshipSnapshots1 = await FirebaseFirestore.instance
        .collection('friendships')
        .where('userId1', isEqualTo: currentUserId)
        .where('status', isEqualTo: 'accepted')
        .get();

    final friendshipSnapshots2 = await FirebaseFirestore.instance
        .collection('friendships')
        .where('userId2', isEqualTo: currentUserId)
        .where('status', isEqualTo: 'accepted')
        .get();

    // Extract friend IDs
    final friendIds = <String>{
      ...friendshipSnapshots1.docs.map((doc) => doc['userId2']),
      ...friendshipSnapshots2.docs.map((doc) => doc['userId1']),
    };

    if (friendIds.isEmpty) return [];

    // Batch-fetch friends' details from the 'users' collection
    final userSnapshots = await FirebaseFirestore.instance
        .collection('users')
        .where(FieldPath.documentId, whereIn: friendIds.toList())
        .get();

    return userSnapshots.docs;
  }

  Future<DocumentReference> _getOrCreateChat(String friendId) async {
    // Check if a chat already exists between the current user and the selected friend
    final chatQuery = await FirebaseFirestore.instance
        .collection('chats')
        .where('participants', arrayContains: currentUserId)
        .get();

    for (var doc in chatQuery.docs) {
      final participants = List<String>.from(doc['participants']);
      if (participants.contains(friendId)) {
        // Chat exists
        return doc.reference;
      }
    }

    // If no chat exists, create one
    final newChatRef = FirebaseFirestore.instance.collection('chats').doc();
    await newChatRef.set({
      'participants': [currentUserId, friendId],
      'createdAt': FieldValue.serverTimestamp(),
    });
    return newChatRef;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Start New Chat')),
      body: FutureBuilder<List<DocumentSnapshot>>(
        future: _fetchFriends(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (!snapshot.hasData || snapshot.data!.isEmpty) {
            return const Center(child: Text('No friends found.'));
          }

          final friends = snapshot.data!;

          return ListView.builder(
            itemCount: friends.length,
            itemBuilder: (context, index) {
              final friendData = friends[index];
              final friendId = friendData.id;
              final friendName = friendData['username'] ?? 'Unknown User';
              final friendProfile = friendData['profilePicture'] ?? '';

              return ListTile(
                leading: CircleAvatar(
                  backgroundImage: friendProfile.isNotEmpty
                      ? AssetImage(friendProfile)
                      : null,
                  child:
                      friendProfile.isEmpty ? const Icon(Icons.person) : null,
                ),
                title: Text(friendName),
                onTap: () async {
                  // Get or create the chat
                  final chatRef = await _getOrCreateChat(friendId);

                  // Navigate to ChatScreen
                  Navigator.pushReplacement(
                    context,
                    MaterialPageRoute(
                      builder: (context) => ChatScreen(
                        chatId: chatRef.id,
                        otherUsername: friendName,
                      ),
                    ),
                  );
                },
              );
            },
          );
        },
      ),
    );
  }
}
