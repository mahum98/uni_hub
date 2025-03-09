import 'package:cloud_firestore/cloud_firestore.dart';

class Engagement {
  final Timestamp time;
  final String type;
  final String userID;

  Engagement({
    required this.time,
    required this.type,
    required this.userID,
  });

  /// Factory method to create an Engagement object from Firestore
  factory Engagement.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    return Engagement(
      time: data['time'] ?? Timestamp.now(),
      type: data['type'] ?? '',
      userID: data['userID'] ?? '',
    );
  }

  /// Convert Engagement object to a Map for Firestore
  Map<String, dynamic> toMap() {
    return {
      'time': time,
      'type': type,
      'userID': userID,
    };
  }
}


class EngagementsCollection {
  final CollectionReference eventsCollection = FirebaseFirestore.instance.collection('events');

  Future<void> addEngagement({
    required String eventID,
    required String userID,
    required String engagementType, // e.g., "like", "comment"
  }) async {
    try {
      Engagement engagement = Engagement(
        time: Timestamp.now(),
        type: engagementType,
        userID: userID,
      );

      // Add engagement to the 'engagements' subcollection within the event
      await eventsCollection
          .doc(eventID)
          .collection('engagements')
          .add(engagement.toMap());

      print('Engagement added successfully for event $eventID by user $userID.');
    } catch (e) {
      print('Error adding engagement: $e');
    }
  }
  Future<void> toggleLike({
  required String eventID,
  required String userID,
  }) async {
  try {
  // Check if the user has already liked the event
  QuerySnapshot snapshot = await eventsCollection
      .doc(eventID)
      .collection('engagements')
      .where('type', isEqualTo: 'like')
      .where('userID', isEqualTo: userID)
      .get();

  if (snapshot.docs.isNotEmpty) {
  // Unlike: Remove the engagement
  await snapshot.docs.first.reference.delete();
  } else {
  // Like: Add a new engagement
  Engagement engagement = Engagement(
  time: Timestamp.now(),
  type: 'like',
  userID: userID,
  );

  await eventsCollection
      .doc(eventID)
      .collection('engagements')
      .add(engagement.toMap());
  }
  } catch (e) {
  print('Error toggling like: $e');
  }
  }

  Future<bool> isLikedByUser({
  required String eventID,
  required String userID,
  }) async {
  try {
  QuerySnapshot snapshot = await eventsCollection
      .doc(eventID)
      .collection('engagements')
      .where('type', isEqualTo: 'like')
      .where('userID', isEqualTo: userID)
      .get();

  return snapshot.docs.isNotEmpty;
  } catch (e) {
  print('Error checking like status: $e');
  return false;
  }
  }


  Future<void> removeEngagement({
    required String eventID,
    required String engagementID,
  }) async {
    try {
      await eventsCollection
          .doc(eventID)
          .collection('engagements')
          .doc(engagementID)
          .delete();

      print('Engagement $engagementID removed successfully.');
    } catch (e) {
      print('Error removing engagement: $e');
    }
  }


  /// Search Engagements by User ID
  Future<List<Map<String, dynamic>>> searchEngagementsByUser({
    required String eventID,
    required String userID,
  }) async {
    List<Map<String, dynamic>> engagements = [];
    try {
      QuerySnapshot snapshot = await eventsCollection
          .doc(eventID)
          .collection('engagements')
          .where('userID', isEqualTo: userID)
          .get();

      for (var doc in snapshot.docs) {
        engagements.add(doc.data() as Map<String, dynamic>);
      }

      print('Found ${engagements.length} engagements for user $userID in event $eventID.');
    } catch (e) {
      print('Error searching for engagements: $e');
    }
    return engagements;
  }

  Future<List<Engagement>> getEngagements(String eventID) async {
    try {
      QuerySnapshot snapshot = await eventsCollection
          .doc(eventID)
          .collection('engagements')
          .get();

      return snapshot.docs
          .map((doc) => Engagement.fromFirestore(doc))
          .toList();
    } catch (e) {
      print('Error fetching engagements: $e');
      return [];
    }
  }

  /// Count Engagements by Type
  Future<int> countEngagementsByType({
    required String eventID,
    required String engagementType,
  }) async {
    try {
      QuerySnapshot snapshot = await eventsCollection
          .doc(eventID)
          .collection('engagements')
          .where('type', isEqualTo: engagementType)
          .get();

      return snapshot.size;
    } catch (e) {
      print('Error counting engagements: $e');
      return 0;
    }
  }

}
