import 'package:cloud_firestore/cloud_firestore.dart';

/// Represents an engagement (e.g., like, share) for an event.
class Engagement {
  final Timestamp time;
  final String type; // e.g., "like", "share"
  final String userID;

  Engagement({
    required this.time,
    required this.type,
    required this.userID,
  });

  /// Creates an Engagement object from a Firestore document.
  factory Engagement.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>? ?? {};
    return Engagement(
      time: data['time'] ?? Timestamp.now(),
      type: data['type'] ?? '',
      userID: data['userID'] ?? '',
    );
  }

  /// Converts the Engagement object to a Map for Firestore storage.
  Map<String, dynamic> toMap() {
    return {
      'time': time,
      'type': type,
      'userID': userID,
    };
  }
}

class EngagementsCollection {
  final CollectionReference eventsCollection =
      FirebaseFirestore.instance.collection('events');

  /// Adds a new engagement (e.g., like, share) to an event.
  Future<void> addEngagement({
    required String eventID,
    required String userID,
    required String engagementType,
  }) async {
    try {
      final engagement = Engagement(
        time: Timestamp.now(),
        type: engagementType,
        userID: userID,
      );
      await eventsCollection
          .doc(eventID)
          .collection('engagements')
          .add(engagement.toMap());
      print(
          'Engagement added successfully for event $eventID by user $userID.');
    } catch (e) {
      print('Error adding engagement: $e');
      throw Exception('Failed to add engagement: $e');
    }
  }

  /// Toggles the like status for a user on an event (add if not liked, remove if liked).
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
        // Unlike: Remove the existing engagement
        await snapshot.docs.first.reference.delete();
      } else {
        // Like: Add a new engagement
        final engagement = Engagement(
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
      throw Exception('Failed to toggle like: $e');
    }
  }

  /// Checks if a user has liked a specific event.
  Future<bool> isLikedByUser({
    required String eventID,
    required String userID,
  }) async {
    try {
      final snapshot = await eventsCollection
          .doc(eventID)
          .collection('engagements')
          .where('type', isEqualTo: 'like')
          .where('userID', isEqualTo: userID)
          .limit(1)
          .get();
      return snapshot.docs.isNotEmpty;
    } catch (e) {
      print('Error checking like status: $e');
      return false;
    }
  }

  /// Removes an engagement by its ID from an event.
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
      throw Exception('Failed to remove engagement: $e');
    }
  }

  /// Searches for all engagements by a specific user within an event.
  Future<List<Map<String, dynamic>>> searchEngagementsByUser({
    required String eventID,
    required String userID,
  }) async {
    try {
      final snapshot = await eventsCollection
          .doc(eventID)
          .collection('engagements')
          .where('userID', isEqualTo: userID)
          .get();
      return snapshot.docs
          .map((doc) => doc.data() as Map<String, dynamic>)
          .toList();
    } catch (e) {
      print('Error searching for engagements: $e');
      return [];
    }
  }

  /// Retrieves all engagements for a specific event.
  Future<List<Engagement>> getEngagements(String eventID) async {
    try {
      final snapshot =
          await eventsCollection.doc(eventID).collection('engagements').get();
      return snapshot.docs.map((doc) => Engagement.fromFirestore(doc)).toList();
    } catch (e) {
      print('Error fetching engagements: $e');
      return [];
    }
  }

  /// Counts the number of engagements of a specific type for an event.
  Future<int> countEngagementsByType({
    required String eventID,
    required String engagementType,
  }) async {
    try {
      final snapshot = await eventsCollection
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
