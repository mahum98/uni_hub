import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:uni_hub/components/friendship.dart';
import 'package:uni_hub/components/user.dart';
import '../themes/chat_page_scaffold.dart';
import 'chat_screen.dart';
import '../components/chat.dart';

class ChatsPage extends StatelessWidget {
  final String currentUserId = FirebaseAuth.instance.currentUser!.uid;

  @override
  Widget build(BuildContext context) {
    return ChatPageScaffold(
      appBar: AppBar(
        title: const Text('My Chats'),
        actions: [
          IconButton(
            icon: const Icon(Icons.add_comment),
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
        stream: ChatCollection()
            .chatCollection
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
            future: StudentUsersCollection()
                .usersCollection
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
                    subtitle: Text('...'),
                    /*FutureBuilder<List<Chat>>(
                      future: chatCollection.getMessages(chat.id).last,
                      builder: (context, messageSnapshot) {
                        if (!messageSnapshot.hasData ||
                            messageSnapshot.data!.isEmpty) {
                          return const Text('No messages yet');
                        }

                        final lastMessage = messageSnapshot.data!.last.text;
                        return Text(
                          lastMessage,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        );
                      },
                    ),*/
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

class StartNewChatScreen extends StatelessWidget {
  final String currentUserId;
  StartNewChatScreen({required this.currentUserId, Key? key}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return ChatPageScaffold(
      appBar: AppBar(title: const Text('Start New Chat')),
      body: FutureBuilder<List<DocumentSnapshot>>(
        future: FriendshipsCollection().getNewFriends(currentUserId),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (!snapshot.hasData || snapshot.data!.isEmpty) {
            return const Center(child: Text('No new friends found.'));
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
                  final chatRef = await _getOrCreateChat(friendId);

                  // Navigate to ChatScreen
                  Navigator.pushReplacement(
                    context,
                    MaterialPageRoute(
                      builder: (context) => ChatScreen(
                        chatId: chatRef,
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

  Future<String> _getOrCreateChat(String friendId) async {
    // Check if a chat already exists between the current user and the selected friend
    final chatQuery = await ChatCollection()
        .chatCollection
        .where('participants', arrayContains: currentUserId)
        .get();

    for (var doc in chatQuery.docs) {
      final participants = List<String>.from(doc['participants']);
      if (participants.contains(friendId)) {
        // Chat exists
        return doc.id;
      }
    }

    // If no chat exists, create one
    final newChatRef =
        ChatCollection().createChatRoom([currentUserId, friendId]);
    return newChatRef;
  }
}
