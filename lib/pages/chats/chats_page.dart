import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:uni_hub/components/friendship.dart';
import 'package:uni_hub/components/user.dart';

import '../../components/chat.dart';
import '../../themes/chat_page_scaffold.dart';
import 'chat_screen.dart';

class ChatsPage extends StatefulWidget {
  const ChatsPage({super.key}); // Added const constructor

  @override
  _ChatsPageState createState() => _ChatsPageState();
}

class _ChatsPageState extends State<ChatsPage> {
  final String _currentUserId = FirebaseAuth.instance.currentUser!.uid;
  late final TextEditingController _searchController;
  late final Stream<QuerySnapshot> _chatStream;
  Map<String, DocumentSnapshot> _userMap = {};

  @override
  void initState() {
    super.initState();
    _searchController = TextEditingController();
    _chatStream = ChatCollection().getChatsAsStream(_currentUserId);
    _searchController.addListener(_onSearchChanged);
  }

  void _onSearchChanged() {
    setState(() {}); // Trigger rebuild only when search changes
  }

  @override
  void dispose() {
    _searchController.removeListener(_onSearchChanged);
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ChatPageScaffold(
      appBar: AppBar(
        title: TextField(
          controller: _searchController,
          style: Theme.of(context).textTheme.titleLarge,
          decoration: InputDecoration(
            hintText: 'Search chats...',
            hintStyle: Theme.of(context).textTheme.titleLarge,
            border: InputBorder.none,
            suffixIcon: _searchController.text.isNotEmpty
                ? IconButton(
                    icon: const Icon(Icons.clear, color: Colors.white),
                    onPressed: () => _searchController.clear(),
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
                    StartNewChatScreen(currentUserId: _currentUserId),
              ),
            ).then((_) => setState(() {})), // Refresh on return
          ),
        ],
      ),
      body: StreamBuilder<QuerySnapshot>(
        stream: _chatStream,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
            return Center(
              child: _searchController.text.isEmpty
                  ? const Text('No conversations found.')
                  : const Text('No chats match your search.'),
            );
          }

          final chats = snapshot.data!.docs;
          final userIds = chats
              .expand((chat) => List<String>.from(chat['participants']))
              .toSet()
              .where((id) => id != _currentUserId)
              .toList();

          return _ChatList(
            chats: chats,
            userIds: userIds,
            currentUserId: _currentUserId,
            searchQuery: _searchController.text,
            onUserMapUpdated: (newUserMap) =>
                setState(() => _userMap = newUserMap),
          );
        },
      ),
    );
  }
}

class _ChatList extends StatefulWidget {
  final List<QueryDocumentSnapshot> chats;
  final List<String> userIds;
  final String currentUserId;
  final String searchQuery;
  final ValueChanged<Map<String, DocumentSnapshot>> onUserMapUpdated;

  const _ChatList({
    required this.chats,
    required this.userIds,
    required this.currentUserId,
    required this.searchQuery,
    required this.onUserMapUpdated,
  });

  @override
  __ChatListState createState() => __ChatListState();
}

class __ChatListState extends State<_ChatList> {
  bool _isLoadingUsers = true;

  @override
  void initState() {
    super.initState();
    _loadUsers();
  }

  Future<void> _loadUsers() async {
    if (widget.userIds.isEmpty) {
      setState(() => _isLoadingUsers = false);
      return;
    }
    try {
      final userSnapshot = await StudentUsersCollection()
          .usersCollection
          .where(FieldPath.documentId, whereIn: widget.userIds)
          .get();
      final newUserMap = {for (var doc in userSnapshot.docs) doc.id: doc};
      widget.onUserMapUpdated(newUserMap); // Update parent state
      setState(() => _isLoadingUsers = false);
    } catch (e) {
      debugPrint('Error loading users: $e');
      setState(() => _isLoadingUsers = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoadingUsers) {
      return const Center(child: CircularProgressIndicator());
    }

    return ListView.builder(
      itemCount: widget.chats.length,
      itemBuilder: (context, index) {
        final chat = widget.chats[index];
        if (!chat.exists) return const SizedBox.shrink();

        final participants = List<String>.from(chat['participants']);
        if (participants.length != 2) return const SizedBox.shrink();

        final otherUserId =
            participants.firstWhere((id) => id != widget.currentUserId);
        final otherUserData = context
            .findAncestorStateOfType<_ChatsPageState>()!
            ._userMap[otherUserId];
        if (otherUserData == null) return const SizedBox.shrink();

        final otherUserName = otherUserData['username'] ?? 'Unknown User';
        final otherUserProfile = otherUserData['profilePicture'] ?? '';

        if (widget.searchQuery.isNotEmpty &&
            !otherUserName
                .toLowerCase()
                .contains(widget.searchQuery.toLowerCase())) {
          return const SizedBox.shrink();
        }

        return _ChatTile(
          chatId: chat.id,
          otherUserName: otherUserName,
          otherUserProfile: otherUserProfile,
        );
      },
    );
  }
}

class _ChatTile extends StatelessWidget {
  final String chatId;
  final String otherUserName;
  final String otherUserProfile;

  const _ChatTile({
    required this.chatId,
    required this.otherUserName,
    required this.otherUserProfile,
  });

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<QuerySnapshot>(
      future: ChatCollection()
          .chatCollection
          .doc(chatId)
          .collection('messages')
          .orderBy('timestamp', descending: true)
          .limit(1)
          .get(),
      builder: (context, messageSnapshot) {
        String lastMessageText = "No messages yet";
        DateTime? lastMessageTime;

        if (messageSnapshot.hasData && messageSnapshot.data!.docs.isNotEmpty) {
          final lastMessage =
              messageSnapshot.data!.docs.first.data() as Map<String, dynamic>;
          lastMessageText = lastMessage['text'] ?? "No text";
          lastMessageTime = (lastMessage['timestamp'] as Timestamp?)?.toDate();
        }

        return ListTile(
          leading: CircleAvatar(
            backgroundImage: otherUserProfile.isNotEmpty
                ? AssetImage(otherUserProfile)
                : null,
            child: otherUserProfile.isEmpty ? const Icon(Icons.person) : null,
          ),
          title: Text(otherUserName),
          subtitle: Text(
            lastMessageText,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          trailing: lastMessageTime != null
              ? Text(
                  TimeOfDay.fromDateTime(lastMessageTime).format(context),
                  style: const TextStyle(fontSize: 12),
                )
              : null,
          onTap: () => Navigator.push(
            context,
            MaterialPageRoute(
              builder: (context) => ChatScreen(
                chatId: chatId,
                otherUsername: otherUserName,
              ),
            ),
          ).then((_) => context
              .findAncestorStateOfType<_ChatsPageState>()
              ?.setState(() {})),
        );
      },
    );
  }
}

class StartNewChatScreen extends StatelessWidget {
  final String currentUserId;

  const StartNewChatScreen(
      {required this.currentUserId, super.key}); // Added const constructor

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
                  if (context.mounted) {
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
                  }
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
      if (participants.contains(friendId)) return doc.id;
    }

    return ChatCollection().createChat([currentUserId, friendId]);
  }
}
