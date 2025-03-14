import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:uni_hub/components/chat.dart';

class Friendship {
  final String userId1;
  final String userId2;
  final String status;
  final Timestamp timestamp;

  Friendship({
    required this.userId1,
    required this.userId2,
    required this.status,
    required this.timestamp,
  });

  factory Friendship.fromFirestore(Map<String, dynamic> data) {
    return Friendship(
      userId1: data['userId1'],
      userId2: data['userId2'],
      status: data['status'],
      timestamp: data['timestamp'],
    );
  }

  Map<String, dynamic> toFirestore() {
    return {
      'userId1': userId1,
      'userId2': userId2,
      'status': status,
      'timestamp': timestamp,
    };
  }
}

class FriendshipsCollection {
  final CollectionReference friendshipsCollection =
      FirebaseFirestore.instance.collection('friendships');

  Stream<List<DocumentSnapshot>> getNewFriendsAsStream(String userId) {
    return FirebaseFirestore.instance
        .collection('friendships')
        .where('userId', isEqualTo: userId)
        .snapshots()
        .map((snapshot) => snapshot.docs);
  }

  Future<String> friendshipStatus(String userId1, String userId2) async {
    try {
      // Fetch the friendship document where the status is "accepted"
      var friendshipQuery = await friendshipsCollection
          .where('userId1', whereIn: [userId1, userId2]).where('userId2',
              whereIn: [userId1, userId2]).get();

      // Check if a document exists
      if (friendshipQuery.docs.isNotEmpty) {
        var doc = friendshipQuery.docs.first.data() as Map<String, dynamic>;
        var status = doc['status'];
        return status;
      }
      return 'none';
    } catch (e) {
      print('Error in friendshipStatus: $e');
      return 'none';
    }
  }

  Future<List<DocumentSnapshot>> getFriends(String userId) async {
    // Get friend references from the 'friendships' collection
    final friendshipSnapshots1 = await FirebaseFirestore.instance
        .collection('friendships')
        .where('userId1', isEqualTo: userId)
        .where('status', isEqualTo: 'accepted')
        .get();

    final friendshipSnapshots2 = await FirebaseFirestore.instance
        .collection('friendships')
        .where('userId2', isEqualTo: userId)
        .where('status', isEqualTo: 'accepted')
        .get();

    // Extract friend IDs
    final friendIds = <String>{
      ...friendshipSnapshots1.docs.map((doc) => doc['userId2']),
      ...friendshipSnapshots2.docs.map((doc) => doc['userId1']),
    };

    if (friendIds.isEmpty) return [];

    // Batch-fetch friends' details from the 'users' collection
    final userSnapshots = await FirebaseFirestore.instance
        .collection('users')
        .where(FieldPath.documentId, whereIn: friendIds.toList())
        .get();

    return userSnapshots.docs;
  }

  Future<List<DocumentSnapshot>> getNewFriends(String userId) async {
    final newFriends = <DocumentSnapshot>[];

    final List<DocumentSnapshot> friends = await getFriends(userId);
    final List<DocumentSnapshot> chats =
        await ChatCollection().getChats(userId);

    final chatParticipantIds = chats.expand((chat) {
      final data = chat.data() as Map<String, dynamic>;
      return data['participants'] as List;
    }).toSet();
    chatParticipantIds.remove(userId);
    for (final friend in friends) {
      if (!chatParticipantIds.contains(friend.id)) {
        newFriends.add(friend);
      }
    }

    return newFriends;
  }

  Future<List<String>> getFriendsIds(String userId) async {
    try {
      final snapshot1 = await friendshipsCollection
          .where('userId1', isEqualTo: userId)
          .where('status', isEqualTo: 'accepted')
          .get();

      final snapshot2 = await friendshipsCollection
          .where('userId2', isEqualTo: userId)
          .where('status', isEqualTo: 'accepted')
          .get();

      final friendIds = <String>{
        ...snapshot1.docs.map((doc) => doc['userId2'] as String),
        ...snapshot2.docs.map((doc) => doc['userId1'] as String),
      };

      return friendIds.toList();
    } catch (e) {
      print('Error fetching friends: $e');
      return [];
    }
  }

  Future<void> addFriendship(String userId1, String userId2) async {
    try {
      await friendshipsCollection.add({
        'userId1': userId1,
        'userId2': userId2,
        'status': 'pending',
        'timestamp': FieldValue.serverTimestamp(),
      });
      print('Friendship request sent.');
    } catch (e) {
      print('Error creating friendship: $e');
    }
  }

  Future<int> getFriendCount(String userID) async {
    var friends = await FriendshipsCollection().getFriendsIds(userID);
    return friends.length;
  }
}
