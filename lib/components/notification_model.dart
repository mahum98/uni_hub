class NotificationModel {
  String receiverId;
  String senderId;
  String type;
  String timestamp;
  String message;
  bool isRead;

  NotificationModel(
      {required this.receiverId,
      required this.senderId,
      required this.type,
      required this.isRead,
      required this.message,
      required this.timestamp});

  Map<String, dynamic> toMap() {
    return {
      'receiverId': receiverId,
      'senderId': senderId,
      'type': type,
      'timestamp': timestamp,
      'message': message,
      'isRead': isRead
    };
  }

// Factory method to create a NotificationModel instance from Firestore data
  factory NotificationModel.fromMap(Map<String, dynamic> data) {
    return NotificationModel(
      receiverId: data['receiverId'] ?? '',
      senderId: data['senderId'] ?? '',
      type: data['type'] ?? '',
      isRead: data['isRead'] ?? false,
      message: data['message'] ?? '',
      timestamp: data['timestamp'] ?? '',
    );
  }
}
