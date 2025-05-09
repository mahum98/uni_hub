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

// Cache for chats, users, app managers, and last messages
  List<Map<String, dynamic>> _cachedChats = []; // Default to empty list
  Map<String, DocumentSnapshot> _cachedUserMap = {}; // Default to empty map
  Map<String, DocumentSnapshot> _cachedAppManagerMap = {}; // Default to empty map
  Set<String> _cachedAppManagerIds = {}; // Default to empty set
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadInitialData();
  }

  Future<void> _loadInitialData() async {
    await _fetchChats();
    if (mounted) {
      setState(() => _isLoading = false);
    }
  }

  Future<void> _fetchChats() async {
    final chatSnapshot = await ChatCollection()
        .getChatsAsStream(currentUserId)
        .first;
    if (chatSnapshot.docs.isNotEmpty) {
      final chats = chatSnapshot.docs;
      final userIds = chats
          .expand((chat) => List<String>.from(chat['participants']))
          .toSet()
          .where((id) => id != currentUserId)
          .toList();

      // Fetch users
      final userSnapshot = await StudentUsersCollection()
          .usersCollection
          .where(FieldPath.documentId, whereIn: userIds)
          .get();
      _cachedUserMap = {for (var doc in userSnapshot.docs) doc.id: doc};

      // Fetch app managers
      final appManagersSnapshot = await FirebaseFirestore.instance
          .collection('appManagers')
          .where(FieldPath.documentId, whereIn: userIds)
          .get();
      _cachedAppManagerIds =
          appManagersSnapshot.docs.map((doc) => doc.id).toSet();
      _cachedAppManagerMap =
      {for (var doc in appManagersSnapshot.docs) doc.id: doc};

      // Fetch last messages and build chat data
      _cachedChats = await Future.wait(chats.map((chat) async {
        final messageSnapshot = await ChatCollection()
            .chatCollection
            .doc(chat.id)
            .collection('messages')
            .orderBy('timestamp', descending: true)
            .limit(1)
            .get();

        DateTime? lastMessageTime;
        String lastMessageText = "No messages yet";
        if (messageSnapshot.docs.isNotEmpty) {
          final lastMessage = messageSnapshot.docs.first.data() as Map<
              String,
              dynamic>;
          lastMessageText = lastMessage['text'] ?? "No text";
          lastMessageTime = (lastMessage['timestamp'] as Timestamp?)?.toDate();
        }

        return {
          'chat': chat,
          'lastMessageTime': lastMessageTime ?? DateTime(1970),
          'lastMessageText': lastMessageText,
        };
      }));

      // Sort chats by lastMessageTime (newest first)
      _cachedChats.sort((a, b) =>
          b['lastMessageTime'].compareTo(a['lastMessageTime']));
    }
  }

  @override
  Widget build(BuildContext context) {
    return ChatPageScaffold(
      appBar: AppBar(
        title: TextField(
          onChanged: (value) => setState(() => searchQuery = value),
          decoration: InputDecoration(
            hintText: 'Tap to Search chats...',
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
            onPressed: () =>
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) =>
                        StartNewChatScreen(currentUserId: currentUserId),
                  ),
                ).then((_) => _fetchChats().then((_) => setState(() {}))),
          ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : StreamBuilder<QuerySnapshot>(
        stream: ChatCollection().getChatsAsStream(currentUserId),
        builder: (context, snapshot) {
          if (snapshot.hasData && snapshot.data!.docs.isNotEmpty) {
            // Update cache when new data arrives
            _fetchChats().then((_) => setState(() {}));
          }

          if (_cachedChats.isEmpty) {
            return Center(
              child: searchQuery.isEmpty
                  ? const Text('No conversations found.')
                  : const Text('No chats match your search.'),
            );
          }

          return ListView.builder(
            itemCount: _cachedChats.length,
            itemBuilder: (context, index) {
              final chatData = _cachedChats[index];
              final chat = chatData['chat'] as DocumentSnapshot;
              final lastMessageText = chatData['lastMessageText'];
              final lastMessageTime = chatData['lastMessageTime'] as DateTime;

              if (!chat.exists) return const SizedBox.shrink();
              final participants = List<String>.from(chat['participants'])
                ..sort();
              if (participants.isEmpty || participants.length != 2) {
                return const SizedBox.shrink();
              }

              final otherUserId = participants.firstWhere((id) =>
              id != currentUserId);
              String otherUserName = 'Unknown User';
              String otherUserProfile = '';

              // Check if the other participant is a user or App Manager
              if (_cachedUserMap.containsKey(otherUserId)) {
                final otherUserData = _cachedUserMap[otherUserId]!;
                otherUserName = otherUserData['username'] ?? 'Unknown User';
                otherUserProfile = otherUserData['profilePicture'] ?? '';
              } else if (_cachedAppManagerIds!.contains(otherUserId) &&
                  _cachedAppManagerMap!.containsKey(otherUserId)) {
                final appManagerDoc = _cachedAppManagerMap![otherUserId]!;
                otherUserName = appManagerDoc.exists
                    ? 'App Manager-${appManagerDoc['managerName'] ?? 'Unknown'}'
                    : 'Unknown Participant';
                otherUserProfile = '';
              } else {
                otherUserName = 'Unknown Participant';
                otherUserProfile = '';
              }

              // Search filter
              if (searchQuery.isNotEmpty &&
                  !otherUserName.toLowerCase().contains(
                      searchQuery.toLowerCase())) {
                return const SizedBox.shrink();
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
                trailing: lastMessageTime != DateTime(1970)
                    ? Text(
                  TimeOfDay.fromDateTime(lastMessageTime).format(context),
                  style: const TextStyle(fontSize: 12),
                )
                    : null,
                onTap: () =>
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (context) =>
                            ChatScreen(
                              chatId: chat.id,
                              otherUsername: otherUserName,
                              otherUserId: otherUserId,
                            ),
                      ),
                    ).then((_) => _fetchChats().then((_) => setState(() {}))),
              );
            },
          );
        },
      ),
    );
  }

  @override
  void dispose() {
    _cachedChats = [];
    _cachedUserMap = {};
    _cachedAppManagerMap = {};
    _cachedAppManagerIds = {};
    super.dispose();
  }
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
