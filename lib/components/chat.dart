import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:uni_hub/components/user.dart';

class TextMessage {
  final String msgId;
  final String senderId;
  final String? senderName; // For one-to-one chats, can be null for group chats
  final String text;
  final DateTime timestamp;
  //final bool isRead;

  TextMessage({
    required this.msgId,
    required this.senderId,
    required this.senderName,
    required this.text,
    required this.timestamp,
    //this.isRead = false,
  });

  /// Converts a Chat instance to a Firestore-compatible map
  Map<String, dynamic> toFirestore() {
    return {
      'senderId': senderId,
      'senderName': senderName,
      'text': text,
      'timestamp': Timestamp.fromDate(timestamp),
      //    'isRead': isRead,
    };
  }

  /// Creates a Chat instance from Firestore data
  factory TextMessage.fromFirestore(Map<String, dynamic> data, String msgId) {
    return TextMessage(
      msgId: msgId,
      senderId: data['senderId'] ?? '',
      senderName: data['senderName'] ?? '',
      text: data['text'] ?? '',
      timestamp: (data['timestamp'] as Timestamp).toDate(),
      //    isRead: data['isRead'] ?? false,
    );
  }
}

/// Handles database interactions for chats
class ChatCollection {
  final CollectionReference chatCollection =
      FirebaseFirestore.instance.collection('chats');

  /// Creates a new chat room
  Future<String> createChat(List<String> participants) async {
    try {
      final docRef = await chatCollection.add({
        'createdAt': Timestamp.now(),
        'participants': participants,
      });
      return docRef.id;
    } catch (e) {
      throw Exception("Failed to create chat room: $e");
    }
  }

  /// Create club chat room
  Future<bool> createClubChat(String clubId) async {
    try {
      final docRef = await chatCollection.doc(clubId);
      docRef.collection('messages').doc();
      return true;
    } catch (e) {
      throw Exception("Failed to create chat room: $e");
    }
  }

  Future<bool> addMemberToChat(String userId, String clubId) async {
    try {
      return true;
    } catch (e) {
      throw e;
    }
  }

  Future<bool> removeMemberFromChat(String userId, String clubId) async {
    try {
      return true;
    } catch (e) {
      throw e;
    }
  }

  /// Fetches chat rooms for a specific participant
  Stream<QuerySnapshot<Object?>> getChatsAsStream(String userId) {
    return chatCollection
        .where('participants', arrayContains: userId)
        .orderBy('createdAt', descending: true)
        .snapshots();
    //.map((snapshot) =>
    //   snapshot.docs.map((doc) => doc as Map<String, dynamic>).toList());
  }

  // Fetches chat rooms for a specific participant
  Future<List<DocumentSnapshot>> getChats(String userId) async {
    try {
      final snapshot = await chatCollection
          .where('participants', arrayContains: userId)
          .orderBy('createdAt', descending: true)
          .get();

      return snapshot.docs;
    } catch (e) {
      print("Error fetching chat rooms: $e");
      return [];
    }
  }

  // Deletes a specific chat room and its messages
  Future<void> deleteChat(String chatId) async {
    try {
      /*final messagesSnapshot =
          await chatCollection.doc(chatId).collection('messages').get();

      for (var doc in messagesSnapshot.docs) {
        await doc.reference.delete();
      }*/
      await chatCollection.doc(chatId).delete();
    } catch (e) {
      throw Exception("Failed to delete chat room: $e");
    }
  }

  /// Sends a new message to a specific chat room
  Future<void> sendMessage({
    required String chatId,
    required String senderId,
    String? senderName,
    required String text,
  }) async {
    try {
      DocumentReference msgRef =
          await chatCollection.doc(chatId).collection('messages').doc();
      final chat = TextMessage(
        msgId: msgRef.id,
        senderId: senderId,
        senderName: senderName,
        text: text,
        timestamp: DateTime.now(),
      );

      msgRef.set(chat.toFirestore());
    } catch (e) {
      throw Exception("Failed to send message: $e");
    }
  }

// Updated to support multiple receivers
  Future<Map<String, String>> getReceiverFcmTokens(
      String chatId, String userId) async {
    final receiverIds = await getReceiverIds(chatId, userId);
    final fcmTokens = <String, String>{};

    for (final receiverId in receiverIds) {
      try {
        final userDoc = await FirebaseFirestore.instance
            .collection('users')
            .doc(receiverId)
            .get();
        if (userDoc.exists && userDoc.data() != null) {
          final fcmToken = userDoc.data()!['fcmToken'] as String? ?? '';
          if (fcmToken.isNotEmpty) {
            fcmTokens[receiverId] = fcmToken;
          }
        }
      } catch (e) {
        print('Error fetching FCM token for $receiverId: $e');
      }
    }
    return fcmTokens;
  }

  Future<List<String>> getReceiverIds(String chatId, String userId) async {
    try {
      // Check if chatId corresponds to a club
      final clubDoc = await FirebaseFirestore.instance
          .collection('clubs')
          .doc(chatId)
          .get();
      if (clubDoc.exists) {
        // Group chat: fetch all member IDs from the club's members subcollection
        final membersSnapshot = await FirebaseFirestore.instance
            .collection('clubs')
            .doc(chatId)
            .collection('members')
            .get();
        final memberIds = membersSnapshot.docs
            .map((doc) => doc.data()['userID'] as String)
            .where((id) => id != userId) // Exclude the sender
            .toList();
        if (memberIds.isEmpty) {
          throw Exception('No other members found in the club.');
        }
        return memberIds;
      }

      // One-on-one chat: proceed as before
      final chat = await chatCollection.doc(chatId).get();
      if (!chat.exists) {
        throw Exception('Chat document does not exist.');
      }
      final data = chat.data() as Map<String, dynamic>?;

      if (data == null || !data.containsKey('participants')) {
        throw Exception('Invalid chat data or missing participants.');
      }
      final participants = data['participants'] as List<dynamic>;
      final receiver =
          participants.firstWhere((p) => p != userId, orElse: () => null);
      if (receiver == null) {
        throw Exception('Receiver not found.');
      }
      return [receiver]; // Return as a list for consistency
    } catch (e) {
      print('Error fetching receiver IDs: $e');
      return [];
    }
  }

  /// Fetches messages from a specific chat room
  Stream<List<TextMessage>> getMessages(String chatId) {
    return chatCollection
        .doc(chatId)
        .collection('messages')
        .orderBy('timestamp', descending: true)
        .snapshots()
        .map((snapshot) => snapshot.docs
            .map((doc) => TextMessage.fromFirestore(doc.data(), doc.id))
            .toList());
  }

  /// Updates a specific message
  Future<void> updateMessage({
    required String chatId,
    required String messageId,
    required String newText,
  }) async {
    try {
      await chatCollection
          .doc(chatId)
          .collection('messages')
          .doc(messageId)
          .update({'text': newText});
    } catch (e) {
      throw Exception("Failed to update message: $e");
    }
  }

  /// Deletes a specific message
  Future<void> deleteMessage({
    required String chatId,
    required String messageId,
  }) async {
    try {
      await chatCollection
          .doc(chatId)
          .collection('messages')
          .doc(messageId)
          .delete();
    } catch (e) {
      throw Exception("Failed to delete message: $e");
    }
  }
}
