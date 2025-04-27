import 'package:cloud_firestore/cloud_firestore.dart';

class NotificationModel {
  final String notificationID;
  final String receiverId;
  final String senderId;
  final String type;
  final String timestamp;
  final String message;
  final bool isRead;
  final Map<String, dynamic>? payload;

  NotificationModel({
    required this.notificationID,
    required this.receiverId,
    required this.senderId,
    required this.type,
    required this.timestamp,
    required this.message,
    required this.isRead,
    this.payload,
  });

  Map<String, dynamic> toMap() {
    return {
      'receiverId': receiverId,
      'senderId': senderId,
      'type': type,
      'timestamp': timestamp,
      'message': message,
      'isRead': isRead,
      'payload': payload,
    };
  }

  factory NotificationModel.fromMap(
      Map<String, dynamic> data, String notificationID) {
    return NotificationModel(
      notificationID: notificationID,
      receiverId: data['receiverId'] ?? '',
      senderId: data['senderId'] ?? '',
      type: data['type'] ?? '',
      timestamp: data['timestamp'] ?? '',
      message: data['message'] ?? '',
      isRead: data['isRead'] ?? false,
      payload: data['payload'] ?? {},
    );
  }

  static Future<NotificationModel> getNotification(
      String notificationId) async {
    try {
      final n = await FirebaseFirestore.instance
          .collection('notifications')
          .doc(notificationId)
          .get();
      return NotificationModel.fromMap(
          n as Map<String, dynamic>, notificationId);
    } catch (e) {
      throw Exception('Failed to get notification: $e');
    }
  }

  static Future<String> getNotificationType(String notificationId) async {
    try {
      final n = await FirebaseFirestore.instance
          .collection('notifications')
          .doc(notificationId)
          .get();
      return n['type'] ?? '';
    } catch (e) {
      throw Exception('Failed to get notification type: $e');
    }
  }

  /// Add a new notification
  static Future<void> addNotification(NotificationModel notification) async {
    try {
      await FirebaseFirestore.instance
          .collection('notifications')
          .doc(notification.notificationID)
          .set(notification.toMap());
    } catch (e) {
      throw Exception('Failed to add notification: $e');
    }
  }

  /// Update an existing notification
  static Future<void> updateNotification(
      String id, Map<String, dynamic> updates) async {
    try {
      await FirebaseFirestore.instance
          .collection('notifications')
          .doc(id)
          .update(updates);
    } catch (e) {
      throw Exception('Failed to update notification: $e');
    }
  }

  static deleteMessageNotifications(String userId, String senderId) async {
    try {
      // Fetch notifications for the user
      final ref = await FirebaseFirestore.instance
          .collection('notifications')
          .where('receiverId', isEqualTo: userId)
          .where('senderId', isEqualTo: senderId)
          .where('type', isEqualTo: 'text_message')
          .get();

      // Delete each notification document
      for (var doc in ref.docs) {
        await FirebaseFirestore.instance
            .collection('notifications')
            .doc(doc.id)
            .delete();
      }
    } catch (e) {
      print("Error deleting text notifications: $e");
    }
  }

  /// Delete a notification
  static Future<void> deleteNotification(String id) async {
    try {
      await FirebaseFirestore.instance
          .collection('notifications')
          .doc(id)
          .delete();
    } catch (e) {
      throw Exception('Failed to delete notification: $e');
    }
  }

  static Future<void> deleteAllNotifications(String receiverId) async {
    try {
      // Fetch notifications for the user
      final ref = await FirebaseFirestore.instance
          .collection('notifications')
          .where('receiverId', isEqualTo: receiverId)
          .get();

      // Delete each notification document
      for (var doc in ref.docs) {
        await FirebaseFirestore.instance
            .collection('notifications')
            .doc(doc.id)
            .delete();
      }
      print("All notifications deleted for user: $receiverId");
    } catch (e) {
      print("Error deleting notifications: $e");
    }
  }

  /// Fetch notifications for a specific receiver
  static Stream<List<NotificationModel>> fetchNotifications(String receiverId) {
    return FirebaseFirestore.instance
        .collection('notifications')
        .where('receiverId', isEqualTo: receiverId)
        .orderBy('timestamp', descending: true)
        .snapshots()
        .map((snapshot) {
      return snapshot.docs
          .map((doc) => NotificationModel.fromMap(doc.data(), doc.id))
          .toList();
    });
  }

  static Future<bool> isTextNotification(
      String currentUserId, String otherUserId) async {
    final docs = await FirebaseFirestore.instance
        .collection('notifications')
        .where('senderId', isEqualTo: otherUserId)
        .where('receiverId', isEqualTo: currentUserId)
        .where('type', isEqualTo: 'text_message')
        .get();
    return docs.docs.isNotEmpty;
  }
}
