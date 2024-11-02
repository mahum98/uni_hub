import 'package:cloud_firestore/cloud_firestore.dart';

Future<List<Map<String, dynamic>>> getFriends(String userId) async {
  final snapshot = await FirebaseFirestore.instance.collection('friendships')
      .where('status', isEqualTo: 'accepted')
      .where('userId1', isEqualTo: userId)
      .get();

  final snapshot2 = await FirebaseFirestore.instance.collection('friendships')
      .where('status', isEqualTo: 'accepted')
      .where('userId2', isEqualTo: userId)
      .get();

  List<Map<String, dynamic>> friends = [];

  // Add friends from both queries
  for (var doc in snapshot.docs) {
    friends.add(doc.data());


    Future<void> addFriendship(String userId1, String userId2) async {
      await FirebaseFirestore.instance.collection('friendships').add({
        'userId1': userId1,
        'userId2': userId2,
        'status': 'accepted',  // or 'pending' if using friend requests
      });
    }

  }
  for (var doc in snapshot2.docs) {
    friends.add(doc.data());
  }

  return friends;
}
