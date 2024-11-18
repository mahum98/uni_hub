class NotificationModel {
  String userId;
  String senderId;
  String type;
  String timestamp;
  String message;
  bool isRead;

  NotificationModel(
      {required this.userId,
      required this.senderId,
      required this.type,
      required this.isRead,
      required this.message,
      required this.timestamp
      });

  Map<String, dynamic> toMap() {
    return {
      'userID': userId,
    'senderID': senderId,
    'type': type,
    'timestamp': timestamp,
    'message':message,
    'isRead':isRead
    };
  }
// Factory method to create a NotificationModel instance from Firestore data
  factory NotificationModel.fromMap(Map<String, dynamic> data) {

    return NotificationModel(
      userId: data['userID'] ?? '',
      senderId: data['senderID'] ?? '',
      type: data['type'] ?? '',
      isRead: data['isRead'] ?? false,
      message: data['message'] ?? '',
      timestamp: data['timestamp'] ?? '',
    );
  }
}
