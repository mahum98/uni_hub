import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:uni_hub/components/chat.dart';
import 'package:uni_hub/components/friendship.dart';
import 'package:uni_hub/components/user.dart';
import 'package:uni_hub/themes/chat_page_scaffold.dart';

import 'chat_screen.dart';

class ChatsPage extends StatefulWidget {
  @override
  _ChatsPageState createState() => _ChatsPageState();
}

class _ChatsPageState extends State<ChatsPage> {
  final String currentUserId = FirebaseAuth.instance.currentUser!.uid;
  String searchQuery = '';

  List<Map<String, dynamic>> _cachedChats = [];
  Map<String, DocumentSnapshot> _cachedUserMap = {};
  Map<String, DocumentSnapshot> _cachedAppManagerMap = {};
  Set<String> _cachedAppManagerIds = {};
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
    final chatSnapshot =
        await ChatCollection().getChatsAsStream(currentUserId).first;
    if (chatSnapshot.docs.isNotEmpty) {
      final chats = chatSnapshot.docs;
      final userIds = chats
          .expand((chat) => List<String>.from(chat['participants']))
          .toSet()
          .where((id) => id != currentUserId)
          .toList();

      final userSnapshot = await StudentUsersCollection()
          .usersCollection
          .where(FieldPath.documentId, whereIn: userIds)
          .get();
      _cachedUserMap = {for (var doc in userSnapshot.docs) doc.id: doc};

      final appManagersSnapshot = await FirebaseFirestore.instance
          .collection('appManagers')
          .where(FieldPath.documentId, whereIn: userIds)
          .get();
      _cachedAppManagerIds =
          appManagersSnapshot.docs.map((doc) => doc.id).toSet();
      _cachedAppManagerMap = {
        for (var doc in appManagersSnapshot.docs) doc.id: doc
      };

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
          final lastMessage =
              messageSnapshot.docs.first.data() as Map<String, dynamic>;
          lastMessageText = lastMessage['text'] ?? "No text";
          lastMessageTime = (lastMessage['timestamp'] as Timestamp?)?.toDate();
        }

        return {
          'chat': chat,
          'lastMessageTime': lastMessageTime ?? DateTime(1970),
          'lastMessageText': lastMessageText,
        };
      }));

      _cachedChats
          .sort((a, b) => b['lastMessageTime'].compareTo(a['lastMessageTime']));
    }
  }

  Future<List<Map<String, dynamic>>> _fetchFriends() async {
    final friendshipsSnapshot1 = await FirebaseFirestore.instance
        .collection('friendships')
        .where('userId1', isEqualTo: currentUserId)
        .where('status', isEqualTo: 'accepted')
        .get();

    final friendshipsSnapshot2 = await FirebaseFirestore.instance
        .collection('friendships')
        .where('userId2', isEqualTo: currentUserId)
        .where('status', isEqualTo: 'accepted')
        .get();

    final friendIds = <String>{};
    for (var doc in friendshipsSnapshot1.docs) {
      friendIds.add(doc.data()['userId2'] as String);
    }
    for (var doc in friendshipsSnapshot2.docs) {
      friendIds.add(doc.data()['userId1'] as String);
    }

    if (friendIds.isEmpty) return [];

    final List<Map<String, dynamic>> friendsList = [];
    final friendIdsList = friendIds.toList();
    for (int i = 0; i < friendIdsList.length; i += 10) {
      final batchIds = friendIdsList.sublist(
          i, i + 10 > friendIdsList.length ? friendIdsList.length : i + 10);
      final usersSnapshot = await FirebaseFirestore.instance
          .collection('users')
          .where(FieldPath.documentId, whereIn: batchIds)
          .get();

      friendsList.addAll(usersSnapshot.docs.map((doc) {
        final data = doc.data();
        return {
          'userId': doc.id,
          'name': data['username'] ?? 'Unknown',
          'profilePicture': data['profilePicture'] ?? '',
        };
      }).toList());
    }

    friendsList.sort((a, b) => a['name'].compareTo(b['name']));
    return friendsList;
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

  @override
  Widget build(BuildContext context) {
    return ChatPageScaffold(
      appBar: AppBar(
        title: TextField(
          onChanged: (value) => setState(() => searchQuery = value),
          decoration: InputDecoration(
            hintText: 'Tap to Search chats...',
            hintStyle:
                TextStyle(color: Theme.of(context).colorScheme.onPrimary),
            border: InputBorder.none,
            suffixIcon: searchQuery.isNotEmpty
                ? IconButton(
                    icon: const Icon(Icons.clear, color: Colors.white),
                    onPressed: () => setState(() => searchQuery = ''),
                  )
                : null,
          ),
        ),
      ),
      body: Column(
        children: [
          Container(
            height: 150.0,
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding:
                  const EdgeInsets.symmetric(horizontal: 8.0, vertical: 8.0),
              child: Row(
                children: [
                  FutureBuilder<List<Map<String, dynamic>>>(
                    future: _fetchFriends(),
                    builder: (context, snapshot) {
                      if (!snapshot.hasData || snapshot.data!.isEmpty) {
                        return const SizedBox.shrink();
                      }
                      return Row(
                        children: snapshot.data!.map((friend) {
                          return Padding(
                            padding:
                                const EdgeInsets.symmetric(horizontal: 8.0),
                            child: GestureDetector(
                              onTap: () async {
                                final chatRef =
                                    await _getOrCreateChat(friend['userId']);
                                Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (context) => ChatScreen(
                                      chatId: chatRef,
                                      otherUsername: friend['name'],
                                      otherUserId: friend['userId'],
                                    ),
                                  ),
                                );
                              },
                              child: SizedBox(
                                width:
                                    80, // Slightly wider to balance the larger avatar
                                height:
                                    150, // Increased height to fit CircleAvatar + spacing + text
                                child: Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    CircleAvatar(
                                      radius: 42, // Total height: 84px
                                      backgroundImage: friend['profilePicture']
                                              .isNotEmpty
                                          ? AssetImage(friend['profilePicture'])
                                          : null,
                                      child: friend['profilePicture'].isEmpty
                                          ? const Icon(Icons.person, size: 36)
                                          : null,
                                    ),
                                    const SizedBox(
                                        height:
                                            8), // space between avatar and text
                                    Text(
                                      friend['name'],
                                      style: const TextStyle(fontSize: 12),
                                      overflow: TextOverflow.ellipsis,
                                      maxLines: 1,
                                      textAlign: TextAlign.center,
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          );
                        }).toList(),
                      );
                    },
                  ),
                ],
              ),
            ),
          ),
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 16.0, vertical: 8.0),
            child: Align(
              alignment: Alignment.centerLeft,
              child: Text(
                'Continue Chatting',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
              ),
            ),
          ),
          Expanded(
            child: _isLoading
                ? const Center(child: CircularProgressIndicator())
                : StreamBuilder<QuerySnapshot>(
                    stream: ChatCollection().getChatsAsStream(currentUserId),
                    builder: (context, snapshot) {
                      if (snapshot.hasData && snapshot.data!.docs.isNotEmpty) {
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
                          final lastMessageTime =
                              chatData['lastMessageTime'] as DateTime;

                          if (!chat.exists) return const SizedBox.shrink();
                          final participants =
                              List<String>.from(chat['participants'])..sort();
                          if (participants.isEmpty ||
                              participants.length != 2) {
                            return const SizedBox.shrink();
                          }

                          final otherUserId = participants
                              .firstWhere((id) => id != currentUserId);
                          String otherUserName = 'Unknown User';
                          String otherUserProfile = '';

                          if (_cachedUserMap.containsKey(otherUserId)) {
                            final otherUserData = _cachedUserMap[otherUserId]!;
                            otherUserName =
                                otherUserData['username'] ?? 'Unknown User';
                            otherUserProfile =
                                otherUserData['profilePicture'] ?? '';
                          } else if (_cachedAppManagerIds
                                  .contains(otherUserId) &&
                              _cachedAppManagerMap.containsKey(otherUserId)) {
                            final appManagerDoc =
                                _cachedAppManagerMap[otherUserId]!;
                            otherUserName = appManagerDoc.exists
                                ? 'App Manager-${appManagerDoc['managerName'] ?? 'Unknown'}'
                                : 'Unknown Participant';
                            otherUserProfile = '';
                          } else {
                            otherUserName = 'Unknown Participant';
                            otherUserProfile = '';
                          }

                          if (searchQuery.isNotEmpty &&
                              !otherUserName
                                  .toLowerCase()
                                  .contains(searchQuery.toLowerCase())) {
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
                            ).then((_) =>
                                _fetchChats().then((_) => setState(() {}))),
                          );
                        },
                      );
                    },
                  ),
          ),
        ],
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
