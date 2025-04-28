import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:uni_hub/components/friendship.dart';
import 'package:uni_hub/components/user.dart';

import '../../components/chat.dart';
import '../../themes/chat_page_scaffold.dart';
import 'chat_screen.dart';

class ChatsPage extends StatefulWidget {
  @override
  _ChatsPageState createState() => _ChatsPageState();
}

class _ChatsPageState extends State<ChatsPage> {
  final String currentUserId = FirebaseAuth.instance.currentUser!.uid;
  String searchQuery = '';

  @override
  Widget build(BuildContext context) {
    return ChatPageScaffold(
      appBar: AppBar(
        title: TextField(
          onChanged: (value) => setState(() => searchQuery = value),
          //style: Theme.of(context).textTheme.titleLarge,
          decoration: InputDecoration(
            hintText: 'Tap to Search chats...',
           // hintStyle: Theme.of(context).textTheme.titleLarge,
            border: InputBorder.none,
            suffixIcon: searchQuery.isNotEmpty
                ? IconButton(
                    icon: const Icon(Icons.clear, color: Colors.white),
                    onPressed: () => setState(() => searchQuery = ''),
                  )
                : null,
          ),
        ),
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
        stream: ChatCollection().getChatsAsStream(currentUserId),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
            return Center(
              child: searchQuery.isEmpty
                  ? const Text('No conversations found.')
                  : const Text('No chats match your search.'),
            );
          }

          final chats = snapshot.data!.docs;
          print(
              "Fetched chats: ${chats.map((doc) => doc.id).toList()}"); // Debug

          final userIds = chats
              .expand((chat) => List<String>.from(chat['participants']))
              .toSet()
              .where((id) => id != currentUserId)
              .toList();

          print("User IDs from participants: $userIds"); // Debug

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

              // Fetch App Managers to identify them dynamically
              return FutureBuilder<QuerySnapshot>(
                  future: FirebaseFirestore.instance
                      .collection('appManagers')
                      .where(FieldPath.documentId, whereIn: userIds)
                      .get(),
                  builder: (context, appManagersSnapshot) {
                    if (!appManagersSnapshot.hasData) {
                      return const Center(child: CircularProgressIndicator());
                    }

                    final appManagerIds = appManagersSnapshot.data!.docs
                        .map((doc) => doc.id)
                        .toSet();

                    return ListView.builder(
                      itemCount: chats.length,
                      itemBuilder: (context, index) {
                        final chat = chats[index];
                        if (!chat.exists) return const SizedBox.shrink();
                        final participants =
                            List<String>.from(chat['participants'])
                              ..sort(); // Ensure sorting
                        print(
                            "Chat ${chat.id} participants: $participants"); // Debug
                        if (participants.isEmpty || participants.length != 2)
                          return const SizedBox.shrink();

                        final otherUserId = participants
                            .firstWhere((id) => id != currentUserId);
                        String otherUserName = 'Unknown User';
                        String otherUserProfile = '';

                        // Check if the other participant is a user or App Manager
                        if (userMap.containsKey(otherUserId)) {
                          // Regular user
                          final otherUserData = userMap[otherUserId]!;
                          otherUserName =
                              otherUserData['username'] ?? 'Unknown User';
                          otherUserProfile =
                              otherUserData['profilePicture'] ?? '';
                        } else if (appManagerIds.contains(otherUserId)) {
                          // App Manager
                          final appManagerDoc =
                              appManagersSnapshot.data!.docs.firstWhere(
                            (doc) => doc.id == otherUserId,
                            orElse: () =>
                                throw Exception('App Manager not found'),
                          );
                          otherUserName =
                              'App Manager-${appManagerDoc['managerName'] ?? 'Unknown'}';
                          otherUserProfile =
                              ''; // No profile picture for App Managers (can be customized)
                        } else {
                          // Unknown participant (handle edge cases)
                          otherUserName = 'Unknown Participant';
                          otherUserProfile = '';
                        }

                        // Search filter
                        if (searchQuery.isNotEmpty &&
                            !otherUserName
                                .toLowerCase()
                                .contains(searchQuery.toLowerCase())) {
                          return const SizedBox.shrink();
                        }

                        return FutureBuilder<QuerySnapshot>(
                          future: ChatCollection()
                              .chatCollection
                              .doc(chat.id)
                              .collection('messages')
                              .orderBy('timestamp', descending: true)
                              .limit(1)
                              .get(),
                          builder: (context, messageSnapshot) {
                            String lastMessageText = "No messages yet";
                            DateTime? lastMessageTime;
                            if (messageSnapshot.hasError)
                              lastMessageText = "...";
                            if (messageSnapshot.hasData &&
                                messageSnapshot.data!.docs.isNotEmpty) {
                              final lastMessage =
                                  messageSnapshot.data!.docs.first.data()
                                      as Map<String, dynamic>;
                              print(
                                  "Last message for chat ${chat.id}: $lastMessage"); // Debug
                              lastMessageText =
                                  lastMessage['text'] ?? "No text";
                              lastMessageTime =
                                  (lastMessage['timestamp'] as Timestamp?)
                                      ?.toDate();
                            }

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
                              subtitle: Text(
                                lastMessageText,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                              trailing: lastMessageTime != null
                                  ? Text(
                                      TimeOfDay.fromDateTime(lastMessageTime)
                                          .format(context),
                                      style: const TextStyle(fontSize: 12),
                                    )
                                  : null,
                              onTap: () => Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (context) => ChatScreen(
                                    chatId: chat.id,
                                    otherUsername: otherUserName,
                                    otherUserId: otherUserId,
                                  ),
                                ),
                              ).then((_) => setState(() {})),
                            );
                          },

                          /*trailing: PopupMenuButton<String>(
                    onSelected: (value) async {
                      if (value == 'Delete') {
                        _confirmDeleteChat(context, chat.id);
                      }
                    },
                    itemBuilder: (context) => [
                      const PopupMenuItem(
                        value: 'Delete',
                        child: Text('Delete Chat'),
                      ),
                    ],
                                        ),*/
                        );
                      },
                    );
                  });
            },
          );
        },
      ),
    );
  }

/* Future<bool?> _confirmDeleteChat(BuildContext context, String chatId) {
    return showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete Chat'),
        content: const Text('Are you sure you want to delete this chat?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () async {
              Navigator.pop(context, true);
              await ChatCollection().deleteChat(chatId);
              Fluttertoast.showToast(msg: 'Chat deleted successfully.');
              */ /*setState(() {

              });*/ /*
            },
            child: const Text('Delete', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
  }*/
}

class StartNewChatScreen extends StatelessWidget {
  final String currentUserId;

  StartNewChatScreen({required this.currentUserId, Key? key}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return ChatPageScaffold(
      appBar: AppBar(
        title: const Text('Start New Chat'),
        actions: [],
      ),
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
                        otherUserId: friendId,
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
    final chatQuery = await ChatCollection()
        .chatCollection
        .where('participants', arrayContains: currentUserId)
        .get();

    for (var doc in chatQuery.docs) {
      final participants = List<String>.from(doc['participants']);
      if (participants.contains(friendId)) {
        return doc.id;
      }
    }

    final newChatRef = ChatCollection().createChat([currentUserId, friendId]);
    return newChatRef;
  }
}
