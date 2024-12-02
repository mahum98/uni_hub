import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:uni_hub/components/user.dart';

/// Represents a single chat message
class Chat {
  final String msgId;
  final String senderId; // For one-to-one chats; can be null for group chats
  final String text;
  final DateTime timestamp;
  //final bool isRead;

  Chat({
    required this.msgId,
    required this.senderId,
    required this.text,
    required this.timestamp,
    //  this.isRead = false,
  });

  /// Converts a Chat instance to a Firestore-compatible map
  Map<String, dynamic> toFirestore() {
    return {
      'senderId': senderId,
      'text': text,
      'timestamp': Timestamp.fromDate(timestamp),
      //    'isRead': isRead,
    };
  }

  /// Creates a Chat instance from Firestore data
  factory Chat.fromFirestore(Map<String, dynamic> data, String msgId) {
    return Chat(
      msgId: msgId,
      senderId: data['senderId'] ?? '',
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
  Future<String> createChatRoom(List<String> participants) async {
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

  /// Fetches chat rooms for a specific participant
  Future<List<DocumentSnapshot>> getChatRooms(String userId) async {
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

  /// Deletes a specific chat room and its messages
  Future<void> deleteChatRoom(String chatRoomId) async {
    try {
      /*final messagesSnapshot =
          await chatCollection.doc(chatRoomId).collection('messages').get();

      for (var doc in messagesSnapshot.docs) {
        await doc.reference.delete();
      }*/
      await chatCollection.doc(chatRoomId).delete();
    } catch (e) {
      throw Exception("Failed to delete chat room: $e");
    }
  }

  /// Sends a new message to a specific chat room
  Future<void> sendMessage({
    required String chatRoomId,
    required String senderId,
    required String text,
  }) async {
    try {
      DocumentReference msgRef =
          await chatCollection.doc(chatRoomId).collection('messages').doc();
      final chat = Chat(
        msgId: msgRef.id,
        senderId: senderId,
        text: text,
        timestamp: DateTime.now(),
      );

      msgRef.set(chat.toFirestore());
    } catch (e) {
      throw Exception("Failed to send message: $e");
    }
  }

  Future<String> getReceiverFcmToken(String chatId, String userId) async {
    try {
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
      final token = await StudentUsersCollection().getFcmToken(receiver);
      return token;
    } catch (e) {
      print('Error fetching FCM token: $e');
      return '';
    }
  }

  Future<String> getReceiverId(String chatId, String userId) async {
    try {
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
      return receiver;
    } catch (e) {
      print('Error fetching Receiver id: $e');
      return '';
    }
  }

  /// Fetches messages from a specific chat room
  Stream<List<Chat>> getMessages(String chatRoomId) {
    return chatCollection
        .doc(chatRoomId)
        .collection('messages')
        .orderBy('timestamp', descending: true)
        .snapshots()
        .map((snapshot) => snapshot.docs
            .map((doc) => Chat.fromFirestore(doc.data(), doc.id))
            .toList());
  }

  /// Updates a specific message
  Future<void> updateMessage({
    required String chatRoomId,
    required String messageId,
    required String newText,
  }) async {
    try {
      await chatCollection
          .doc(chatRoomId)
          .collection('messages')
          .doc(messageId)
          .update({'text': newText});
    } catch (e) {
      throw Exception("Failed to update message: $e");
    }
  }

  /// Deletes a specific message
  Future<void> deleteMessage({
    required String chatRoomId,
    required String messageId,
  }) async {
    try {
      await chatCollection
          .doc(chatRoomId)
          .collection('messages')
          .doc(messageId)
          .delete();
    } catch (e) {
      throw Exception("Failed to delete message: $e");
    }
  }
}
