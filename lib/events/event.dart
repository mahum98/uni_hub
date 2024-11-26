import 'package:cloud_firestore/cloud_firestore.dart';
class Event {
  final String clubID;
  final String description;
  final Timestamp eventDate;
  final String eventName;
  final String eventType;
  final bool isPublic;
  final String location;
  final Timestamp postedAt;
  final String postedBy;
  //
  // // Optional: Subcollections
  // final List<Engagement>? engagements;
  // final List<RegisteredUser>? registeredUsers;

  Event({
    required this.clubID,
    required this.description,
    required this.eventDate,
    required this.eventName,
    required this.eventType,
    required this.isPublic,
    required this.location,
    required this.postedAt,
    required this.postedBy,
    // this.engagements,
    // this.registeredUsers,
  });

  /// Factory method to create an Event object from Firestore
  factory Event.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    return Event(
      clubID: data['clubID'] ?? '',
      description: data['description'] ?? '',
      eventDate: data['eventDate'] ?? Timestamp.now(),
      eventName: data['eventName'] ?? '',
      eventType: data['eventType'] ?? '',
      isPublic: data['isPublic'] ?? false,
      location: data['location'] ?? '',
      postedAt: data['postedAt'] ?? Timestamp.now(),
      postedBy: data['postedBy'] ?? '',
    );
  }

  /// Convert Event object to a Map for Firestore
  Map<String, dynamic> toMap() {
    return {
      'clubID': clubID,
      'description': description,
      'eventDate': eventDate,
      'eventName': eventName,
      'eventType': eventType,
      'isPublic': isPublic,
      'location': location,
      'postedAt': postedAt,
      'postedBy': postedBy,
    };
  }
}
