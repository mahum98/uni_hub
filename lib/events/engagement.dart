// Engagement subcollection model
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

  /// Add an Engagement to an Event
  Future<void> addEngagement({
    required String eventID,
    required String userID,
    required String engagementType, // e.g., "like", "comment", etc.
    required String engagementContent, // For comments or any other content
  }) async {
    try {
      // Add a new engagement document with an auto-generated ID
      DocumentReference engagementRef =
      eventsCollection.doc(eventID).collection('engagements').doc();

      await engagementRef.set({
        'userID': userID,
        'engagementType': engagementType,
        'engagementContent': engagementContent,
        'engagedAt': FieldValue.serverTimestamp(),
      });

      print('Engagement added successfully for event $eventID by user $userID.');
    } catch (e) {
      print('Error adding engagement: $e');
    }
  }

  /// Remove an Engagement by its ID
  Future<void> removeEngagement({
    required String eventID,
    required String engagementID,
  }) async {
    try {
      DocumentReference engagementRef =
      eventsCollection.doc(eventID).collection('engagements').doc(engagementID);

      await engagementRef.delete();

      print('Engagement $engagementID removed successfully from event $eventID.');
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

  /// Fetch All Engagements for an Event
  Future<List<Map<String, dynamic>>> getAllEngagements(String eventID) async {
    List<Map<String, dynamic>> engagements = [];
    try {
      QuerySnapshot snapshot = await eventsCollection
          .doc(eventID)
          .collection('engagements')
          .get();

      for (var doc in snapshot.docs) {
        engagements.add(doc.data() as Map<String, dynamic>);
      }

      print('Fetched ${engagements.length} engagements for event $eventID.');
    } catch (e) {
      print('Error fetching engagements: $e');
    }
    return engagements;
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
          .where('engagementType', isEqualTo: engagementType)
          .get();

      int count = snapshot.size;
      print('Counted $count engagements of type $engagementType for event $eventID.');
      return count;
    } catch (e) {
      print('Error counting engagements: $e');
      return 0;
    }
  }
}
void main() async {
  EngagementsCollection engagements = EngagementsCollection();

  // Add an engagement to an event
  await engagements.addEngagement(
    eventID: 'event123',
    userID: 'user456',
    engagementType: 'like',
    engagementContent: '', // Empty for likes
  );

  // Add a comment to an event
  await engagements.addEngagement(
    eventID: 'event123',
    userID: 'user456',
    engagementType: 'comment',
    engagementContent: 'Great event!',
  );

  // Remove an engagement
  await engagements.removeEngagement(
    eventID: 'event123',
    engagementID: 'engagement789',
  );

  // Search engagements by user
  List<Map<String, dynamic>> userEngagements = await engagements.searchEngagementsByUser(
    eventID: 'event123',
    userID: 'user456',
  );

  print('User Engagements: $userEngagements');

  // Get all engagements for an event
  List<Map<String, dynamic>> allEngagements = await engagements.getAllEngagements('event123');
  print('All Engagements: $allEngagements');

  // Count likes for an event
  int likeCount = await engagements.countEngagementsByType(
    eventID: 'event123',
    engagementType: 'like',
  );
  print('Total Likes: $likeCount');
}
