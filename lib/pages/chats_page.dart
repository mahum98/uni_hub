import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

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
          return ListView.builder(
            itemCount: chats.length,
            itemBuilder: (context, index) {
              final chat = chats[index];
              final participants = List<String>.from(chat['participants']);

              // Get the other user's ID
              final String otherUserId =
                  participants.firstWhere((id) => id != currentUserId);

              return FutureBuilder<DocumentSnapshot>(
                future: FirebaseFirestore.instance
                    .collection('users')
                    .doc(otherUserId)
                    .get(),
                builder: (context, userSnapshot) {
                  if (!userSnapshot.hasData) {
                    return const ListTile(
                      title: Text('Loading...'),
                    );
                  }

                  final otherUserData = userSnapshot.data!;
                  final otherUserName =
                      otherUserData['username'] ?? 'Unknown User';
                  final otherUserProfile =
                      otherUserData['profilePicture'] ?? '';

                  return Padding(
                    padding: const EdgeInsets.symmetric(
                        vertical: 5.0,
                        horizontal: 2.0),
                    child: ListTile(
                      leading: CircleAvatar(
                        backgroundImage: otherUserProfile.isNotEmpty
                            ? AssetImage(otherUserProfile)
                            : null,
                        child: otherUserProfile.isEmpty
                            ? const Icon(Icons.person)
                            : null,
                      ),
                      tileColor: Theme.of(context).colorScheme.secondary,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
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
                              messageSnapshot.data!.docs.first['text'] ?? '';
                          return Text(
                            lastMessage,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context).textTheme.titleLarge,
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
    String currentUserId) async* {
  // Query for userId1 matches
  final userId1Stream = FirebaseFirestore.instance
      .collection('friendships')
      .where('userId1', isEqualTo: currentUserId)
      .where('status', isEqualTo: 'accepted')
      .snapshots();

  // Query for userId2 matches
  final userId2Stream = FirebaseFirestore.instance
      .collection('friendships')
      .where('userId2', isEqualTo: currentUserId)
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
  final String currentUserId;

  const StartNewChatScreen({required this.currentUserId, Key? key})
      : super(key: key);

  Future<DocumentReference> _getOrCreateChat(String friendId) async {
    // Check if a chat already exists between the current user and the selected friend
    final chatQuery = await FirebaseFirestore.instance
        .collection('chats')
        .where('participants', arrayContains: currentUserId)
        .get();

    // Look for a chat with the selected friend
    for (var doc in chatQuery.docs) {
      List<dynamic> participants = doc['participants'];
      if (participants.contains(friendId)) {
        // Chat already exists, return its reference
        return doc.reference;
      }
    }

    // If no chat exists, create a new one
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
      body: StreamBuilder<List<QueryDocumentSnapshot>>(
        stream: getFriendships(currentUserId),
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
              final String friendId = (friendship['userId1'] == currentUserId)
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
                      // Get or create the chat
                      final chatRef = await _getOrCreateChat(friendId);

                      // Navigate to the ChatScreen with the chat ID and friend's username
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
          );
        },
      ),
    );
  }
}
