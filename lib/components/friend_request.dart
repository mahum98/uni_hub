

// Helper class to represent a FriendRequest
class FriendRequest {
  String senderID;
  String senderUsername;
  DateTime timestamp;

  FriendRequest({
    required this.senderID,
    required this.senderUsername,
    required this.timestamp,
  });

  // Convert FriendRequest to a map for Firebase storage
  Map<String, dynamic> toMap() {
    return {
      'senderID': senderID,
      'senderUsername': senderUsername,
      'timestamp': timestamp.toIso8601String(),
    };
  }

  // Factory method to create a FriendRequest from a Firebase map
  factory FriendRequest.fromMap(Map<String, dynamic> map) {
    return FriendRequest(
      senderID: map['senderID'],
      senderUsername: map['senderUsername'],
      timestamp: DateTime.parse(map['timestamp']),
    );
  }
}