/*
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:uni_hub/components/user.dart';
import 'package:rxdart/rxdart.dart';

class Chat {
  final String chatID;
  final DateTime createdAt;
  final List<String> participants;

  Chat(
      {required this.chatID,
      required this.createdAt,
      required this.participants});

  factory Chat.fromFirestore(Map<String, dynamic> data, String chatID) {
    DateTime parsedDate;

    if (data['createdAt'] is Timestamp) {
      // If it's a Firestore Timestamp, convert it to DateTime
      parsedDate = (data['createdAt'] as Timestamp).toDate();
    } else if (data['createdAt'] is DateTime) {
      // If it's already a DateTime, use it directly
      parsedDate = data['createdAt'] as DateTime;
    } else if (data['createdAt'] is String) {
      // If it's a String, try parsing it
      try {
        parsedDate = DateTime.parse(data['createdAt']);
      } catch (e) {
        print('Failed to parse createdAt string: $e');
        parsedDate = DateTime.now(); // Fallback to current time
      }
    } else {
      // Fallback for unexpected formats
      print('Unexpected format for createdAt: ${data['createdAt']}');
      parsedDate = DateTime.now();
    }

    return Chat(
      chatID: chatID,
      chatName: data['chatName'] ?? 'Unknown Chat',
      chatCreatorId: data['chatCreatorId'] ?? 'Unknown Creator',
      chatDescription: data['chatDescription'] ?? 'No description available',
      createdAt: parsedDate,
      participants: data['participants'] ?? 0,
    );
  }

  /// Converts a Chat instance to a Firestore-compatible map
  Map<String, dynamic> toFirestore() {
    return {
      'chatName': chatName,
      'chatCreatorId': chatCreatorId,
      'chatDescription': chatDescription,
      'createdAt': Timestamp.fromDate(createdAt),
      'participants': participants
    };
  }
}

class ChatsCollection {
  final CollectionReference chatsCollection =
      FirebaseFirestore.instance.collection('chats');
// Get chat data along with member count
  Future<Map<String, dynamic>?> getChatData(String chatID) async {
    try {
      DocumentSnapshot chatDoc = await chatsCollection.doc(chatID).get();

      if (chatDoc.exists) {
        Map<String, dynamic> chatData = chatDoc.data() as Map<String, dynamic>;
        return chatData;
      } else {
        print('Chat not found for ID: $chatID');
      }
    } catch (e) {
      print('Error fetching chat data: $e');
    }
    return null;
  }

  /// Create a new chat
  Future<void> createNewChat({
    required String chatCreatorId,
    required String chatName,
    required String chatDescription,
  }) async {
    try {
      DocumentReference chatRef = chatsCollection.doc();
      String chatID = chatRef.id;
      DateTime createdAt = DateTime.now();

      // Create a new chat object
      Chat newChat = Chat(
          chatID: chatID,
          chatName: chatName,
          chatCreatorId: chatCreatorId,
          chatDescription: chatDescription,
          createdAt: createdAt,
          participants: 0);

      // Add the chat to the Firestore `chats` collection
      await chatRef.set(newChat.toFirestore());

      // Add the creator as the first member with 'admin' role
      await addUserToChat(
        userID: chatCreatorId,
        chatID: chatID,
        userName: await StudentUsersCollection().getUsername(chatCreatorId),
        role: 'admin',
      );

      print(
          'Chat "$chatName" created successfully with first member as admin!');
    } catch (e) {
      print('Error creating new chat: $e');
    }
  }

  Future<bool> checkMembership(String chatID, String userID) async {
    try {
      final snapshot = await chatsCollection
          .doc(chatID)
          .collection('chatMembers')
          .doc(userID)
          .get();
      // Return true if the document exists, otherwise false
      return snapshot.exists;
    } catch (e) {
      print('Error checking membership: $e');
      return false;
    }
  }

  /// Get the role of a user in a specific chat
  Future<String?> getUserRoleInChat(String chatID, String userID) async {
    try {
      // Reference to the user's document in the chatMembers subcollection
      DocumentSnapshot memberDoc = await chatsCollection
          .doc(chatID)
          .collection('chatMembers')
          .doc(userID)
          .get();

      // Check if the document exists
      if (memberDoc.exists) {
        Map<String, dynamic> memberData =
            memberDoc.data() as Map<String, dynamic>;

        // Return the 'role' field from the document
        return memberData['role'] as String?;
      } else {
        print('User $userID is not a member of chat $chatID.');
        return null;
      }
    } catch (e) {
      print('Error fetching user role in chat $chatID: $e');
      return null;
    }
  }

  /// Change the role of a user in a chat
  Future<void> changeUserRole({
    required String userID,
    required String chatID,
    required String newRole,
  }) async {
    if (!['admin', 'member'].contains(newRole)) {
      throw ArgumentError("Invalid role: $newRole");
    }

    try {
      DocumentReference memberRef =
          chatsCollection.doc(chatID).collection('chatMembers').doc(userID);

      // Update the user's role
      await memberRef.update({'role': newRole});

      print("User $userID's role updated to $newRole in chat $chatID.");
    } catch (e) {
      print("Error changing user role in chat: $e");
    }
  }

  /// Add a user to the chat with a specific role
  Future<void> addUserToChat({
    required String userID,
    required String chatID,
    required String userName,
    required String role,
  }) async {
    try {
      DocumentReference chatRef = chatsCollection.doc(chatID);
      DocumentReference memberRef =
          chatRef.collection('chatMembers').doc(userID);

      // Add the user to the chat's members subcollection
      await memberRef.set({
        'userName': userName,
        'role': role,
        'joinedAt': FieldValue.serverTimestamp(),
      });

      // Increment the chat's member count
      await chatRef.update({
        'participants': FieldValue.increment(1),
      });

      print("User $userID added to chat $chatID with role $role.");
    } catch (e) {
      print("Error adding user to chat: $e");
    }
  }

  /// Remove a user from a chat
  Future<void> removeUserFromChat({
    required String userID,
    required String chatID,
  }) async {
    try {
      DocumentReference chatRef = chatsCollection.doc(chatID);
      DocumentReference memberRef =
          chatRef.collection('chatMembers').doc(userID);

      // Remove the user from the chat's members subcollection
      await memberRef.delete();

      // Decrement the chat's member count
      await chatRef.update({
        'participants': FieldValue.increment(-1),
      });

      print("User $userID removed from chat $chatID.");
    } catch (e) {
      print("Error removing user from chat: $e");
    }
  }

  /// Fetch all members of a chat
  Future<List<ChatMember>> fetchChatMembers(String chatID) async {
    try {
      QuerySnapshot membersSnapshot =
          await chatsCollection.doc(chatID).collection('chatMembers').get();

      List<ChatMember> members = membersSnapshot.docs.map((doc) {
        return ChatMember.fromFirestore(
            doc.data() as Map<String, dynamic>, doc.id);
      }).toList();

      print("Fetched ${members.length} members from chat $chatID.");
      return members;
    } catch (e) {
      print("Error fetching members for chat $chatID: $e");
      return [];
    }
  }

  /// Delete a chat
  Future<void> deleteChat(String chatID) async {
    try {
      // Delete all members of the chat
      CollectionReference membersRef =
          chatsCollection.doc(chatID).collection('chatMembers');
      QuerySnapshot membersSnapshot = await membersRef.get();
      for (var member in membersSnapshot.docs) {
        await member.reference.delete();
      }

      // Delete the chat document
      await chatsCollection.doc(chatID).delete();

      print('Chat with ID $chatID deleted successfully.');
    } catch (e) {
      print('Error deleting chat: $e');
    }
  }

  Stream<List<Chat>> getAllChats(String userId) {
    return Rx.combineLatest2(
      getAdminChats(userId),
      getMemberChats(userId),
      (List<Chat> adminChats, List<Chat> memberChats) {
        return {...adminChats, ...memberChats}
            .toList(); // Merge without duplicates
      },
    );
  }

  Stream<List<Chat>> getAdminChats(String userId) {
    return FirebaseFirestore.instance
        .collection('chats')
        .snapshots()
        .asyncMap((snapshot) async {
      final chats = <Chat>[];
      for (var doc in snapshot.docs) {
        final members = await doc.reference.collection('chatMembers').get();
        final isMember = members.docs.any((member) {
          final data = member.data();
          return data['role'] == 'admin' && member.id == userId;
        });
        if (isMember) {
          chats.add(Chat.fromFirestore(doc.data(), doc.id));
        }
      }
      return chats;
    });
  }

  Stream<List<Chat>> getMemberChats(String userId) {
    return FirebaseFirestore.instance
        .collection('chats')
        .snapshots()
        .asyncMap((snapshot) async {
      final chats = <Chat>[];
      for (var doc in snapshot.docs) {
        final members = await doc.reference.collection('chatMembers').get();
        final isMember = members.docs.any((member) {
          final data = member.data();
          return data['role'] == 'member' && member.id == userId;
        });
        if (isMember) {
          chats.add(Chat.fromFirestore(doc.data(), doc.id));
        }
      }
      return chats;
    });
  }

  /// Search chats by name
  Future<List<Chat>> searchChatsByName(String searchTerm) async {
    try {
      QuerySnapshot snapshot = await chatsCollection
          .where('chatName', isGreaterThanOrEqualTo: searchTerm)
          .where('chatName', isLessThanOrEqualTo: searchTerm + '\uf8ff')
          .get();

      List<Chat> chats = snapshot.docs.map((doc) {
        return Chat.fromFirestore(doc.data() as Map<String, dynamic>, doc.id);
      }).toList();

      print('Found ${chats.length} chats matching $searchTerm');
      return chats;
    } catch (e) {
      print('Error searching for chats: $e');
      return [];
    }
  }
}

class ChatMember {
  final String userID;
  final String userName;
  final String role;
  final DateTime joinedAt;

  ChatMember({
    required this.userID,
    required this.userName,
    required this.role,
    required this.joinedAt,
  });

  factory ChatMember.fromFirestore(Map<String, dynamic> data, String userID) {
    return ChatMember(
      userID: userID,
      userName: data['userName'] ?? 'Unknown User',
      role: data['role'] ?? 'member',
      joinedAt: (data['joinedAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
    );
  }
}
*/
