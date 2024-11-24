import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../themes/chat_page_scaffold.dart';
import '../themes/custom_scaffold.dart';
import 'chat_screen.dart';

class ChatsPage extends StatelessWidget {
  final DocumentReference currentUserRef = FirebaseFirestore.instance
      .collection('users')
      .doc(FirebaseAuth.instance.currentUser!.uid);

  @override
  Widget build(BuildContext context) {
    return ChatPageScaffold(
      appBar: AppBar(
        title: const Text('Chats'),
        actions: [
          IconButton(
            icon: const Icon(Icons.chat),
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(
                builder: (context) =>
                    StartNewChatScreen(currentUserRef: currentUserRef),
              ),
            ),
          ),
        ],
      ),
      body: StreamBuilder<QuerySnapshot>(
        stream: FirebaseFirestore.instance
            .collection('chats')
            .where('participants', arrayContains: currentUserRef)
            .snapshots(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
            return const Center(child: Text('No conversations found.'));
          }

          final chats = snapshot.data!.docs;
          return ListView.builder(
            itemCount: chats.length,
            itemBuilder: (context, index) {
              final chat = chats[index];
              final participants = chat['participants'] as List<dynamic>;

              // Get the other user's reference
              final DocumentReference otherUserRef =
                  participants.firstWhere((ref) => ref != currentUserRef)
                      as DocumentReference;

              return FutureBuilder<DocumentSnapshot>(
                future: otherUserRef.get(),
                builder: (context, userSnapshot) {
                  if (!userSnapshot.hasData) {
                    return const ListTile(
                      title: Text('Loading...'),
                    );
                  }

                  final otherUserData = userSnapshot.data!;
                  final otherUserName = otherUserData['username'] ??
                      'Unknown User'; // Fetch username dynamically.
                  final otherUserProfile =
                      otherUserData['profilePicture'] ?? Icon(Icons.favorite);
                  return ListTile(
                    leading: CircleAvatar(
                        backgroundImage: AssetImage(otherUserProfile)),
                    tileColor: Theme.of(context).colorScheme.secondary,
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8)),
                    title: Text(
                      otherUserName,
                      style: Theme.of(context).textTheme.bodyLarge,
                    ),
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
                            messageSnapshot.data!.docs.first['text'] ??
                                'start chat...';
                        return Text(
                          lastMessage,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.titleMedium,
                        );
                      },
                    ),
                    onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (context) => ChatScreen(chatId: chat.id, otherUsername: otherUserName,),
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

Stream<List<QueryDocumentSnapshot>> getFriendships(
    DocumentReference currentUserId) async* {
  // Query for userId1 matches
  final userId1Stream = FirebaseFirestore.instance
      .collection('friendships')
      .where('userId1', isEqualTo: currentUserId.id)
      .where('status', isEqualTo: 'accepted')
      .snapshots();

  // Query for userId2 matches
  final userId2Stream = FirebaseFirestore.instance
      .collection('friendships')
      .where('userId2', isEqualTo: currentUserId.id)
      .where('status', isEqualTo: 'accepted')
      .snapshots();

  // Combine the results from both streams
  await for (final userId1Snapshot in userId1Stream) {
    final userId2Snapshot = await userId2Stream.first;
    final combinedDocs = [...userId1Snapshot.docs, ...userId2Snapshot.docs];
    yield combinedDocs;
  }
}

class StartNewChatScreen extends StatelessWidget {
  final DocumentReference currentUserRef;

  const StartNewChatScreen({required this.currentUserRef});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Start New Chat')),
      body: StreamBuilder<List<QueryDocumentSnapshot>>(
        stream: getFriendships(currentUserRef),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (!snapshot.hasData || snapshot.data!.isEmpty) {
            return const Center(child: Text('No friends found.'));
          }

          final friendships = snapshot.data!;
          return ListView.builder(
            itemCount: friendships.length,
            itemBuilder: (context, index) {
              final friendship = friendships[index];
              final String friendId =
                  (friendship['userId1'] == currentUserRef.id)
                      ? friendship['userId2']
                      : friendship['userId1'];

              return FutureBuilder<DocumentSnapshot>(
                future: FirebaseFirestore.instance
                    .collection('users')
                    .doc(friendId)
                    .get(),
                builder: (context, userSnapshot) {
                  if (!userSnapshot.hasData) {
                    return const ListTile(
                      title: Text('Loading...'),
                    );
                  }

                  final friendData = userSnapshot.data!;
                  final friendName = friendData['username'] ?? 'Unknown User';
                  final friendProfile = friendData['profilePicture'] ?? '';

                  return ListTile(
                    leading: CircleAvatar(
                      backgroundImage: friendProfile.isNotEmpty
                          ? NetworkImage(friendProfile)
                          : null,
                      child: friendProfile.isEmpty
                          ? const Icon(Icons.person)
                          : null,
                    ),
                    title: Text(friendName),
                    onTap: () async {
                      final chatQuery = await FirebaseFirestore.instance
                          .collection('chats')
                          .where('participants', arrayContainsAny: [
                            [currentUserRef.id, friendId],
                            [friendId, currentUserRef.id],
                          ])
                          .limit(1)
                          .get();

                      DocumentReference chatRef;

                      if (chatQuery.docs.isEmpty) {
                        // Create a new chat if none exists
                        chatRef = FirebaseFirestore.instance
                            .collection('chats')
                            .doc();
                        await chatRef.set({
                          'participants': [currentUserRef.id, friendId],
                          'createdAt': FieldValue.serverTimestamp(),
                        });
                      } else {
                        chatRef = chatQuery.docs.first.reference;
                      }

                      Navigator.pushReplacement(
                        context,
                        MaterialPageRoute(
                          builder: (context) => ChatScreen(chatId: chatRef.id, otherUsername: friendName),
                        ),
                      );
                    },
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
