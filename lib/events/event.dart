import 'package:cloud_firestore/cloud_firestore.dart';
class Event {
  final String eventID;
  final String clubID;
  final String description;
  final Timestamp eventDate;
  final String? eventTimeFrame;
  final String eventName;
  final String eventType;
  final bool isPublic;
  final String location;
  final Timestamp postedAt;
  final String postedBy;
  final String? googleFormLink;
  final bool happened;

  Event({
    required this.eventID,
    required this.clubID,
    required this.description,
    required this.eventDate,
    this.eventTimeFrame,
    required this.eventName,
    required this.eventType,
    required this.isPublic,
    required this.location,
    required this.postedAt,
    required this.postedBy,
    this.googleFormLink,
    required this.happened
  });

  /// Factory method to create an Event object from Firestore Document
  factory Event.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>? ?? {};
    return Event(
      eventID: doc.id,
      clubID: data['clubID'] ?? '',
      description: data['description'] ?? '',
      eventDate: data['eventDate'] as Timestamp? ?? Timestamp.now(),
      eventTimeFrame: data['eventTimeFrame'] as String?,
      eventName: data['eventName'] ?? '',
      eventType: data['eventType'] ?? '',
      isPublic: data['isPublic'] as bool? ?? false,
      location: data['location'] ?? '',
      postedAt: data['postedAt'] as Timestamp? ?? Timestamp.now(),
      postedBy: data['postedBy'] ?? '',
      googleFormLink: data['googleFormLink'] as String?,
      happened: data['happened'] as bool? ?? false,
    );
  }

  /// Convert Event object to a Map for Firestore
  Map<String, dynamic> toMap() {
    return {
      'clubID': clubID,
      'description': description,
      'eventDate': eventDate,
      'eventTimeFrame': eventTimeFrame,
      'eventName': eventName,
      'eventType': eventType,
      'isPublic': isPublic,
      'location': location,
      'postedAt': postedAt,
      'postedBy': postedBy,
      'googleFormLink': googleFormLink,
      'happened':happened
    };
  }
}

class EventCollection {
  final CollectionReference eventsRef = FirebaseFirestore.instance.collection('events');

  /// Add a new event to Firestore
  Future<void> addEvent(Event event) async {
    try {
      await eventsRef.add(event.toMap());
      print("Event added successfully!");
    } catch (e) {
      print("Failed to add event: $e");
    }
  }

  /// Remove an event by its ID from Firestore
  Future<void> removeEvent(String eventId) async {
    try {
      await eventsRef.doc(eventId).delete();
      print("Event removed successfully!");
    } catch (e) {
      print("Failed to remove event: $e");
    }
  }

  /// Update an existing event in Firestore by ID
  Future<void> updateEvent(String eventId, Event updatedEvent) async {
    try {
      await eventsRef.doc(eventId).update(updatedEvent.toMap());
      print("Event updated successfully!");
    } catch (e) {
      print("Failed to update event: $e");
    }
  }

  /// Fetch a single event by its ID from Firestore
  Future<Event?> getEventById(String eventId) async {
    try {
      DocumentSnapshot doc = await eventsRef.doc(eventId).get();
      if (doc.exists) {
        return Event.fromFirestore(doc);
      } else {
        print("No event found with the given ID.");
        return null;
      }
    } catch (e) {
      print("Failed to fetch event: $e");
      return null;
    }
  }

  /// Fetch all events from Firestore
  Future<List<Event>> getAllEvents() async {
    try {
      QuerySnapshot querySnapshot = await eventsRef.get();
      return querySnapshot.docs
          .map((doc) => Event.fromFirestore(doc))
          .toList();
    } catch (e) {
      print("Failed to fetch events: $e");
      return [];
    }
  }

  /// Fetch events by clubID from Firestore
  Future<List<Event>> getEventsByClub(String clubID) async {
    try {
      QuerySnapshot querySnapshot = await eventsRef
          .where('clubID', isEqualTo: clubID)
          .get();
      return querySnapshot.docs
          .map((doc) => Event.fromFirestore(doc))
          .toList();
    } catch (e) {
      print("Failed to fetch events by club: $e");
      return [];
    }
  }
  Future<void> registerUserToEvent(String eventID, String userID, String userName, Map<String, dynamic> eventData) async {
    try {
      await FirebaseFirestore.instance
          .collection('events')
          .doc(eventID)
          .collection('registeredUsers')
          .doc(userID)
          .set({
        'userName': userName,
        'registeredAt': FieldValue.serverTimestamp(),
      });
      print("User registered successfully!");
    } catch (e) {
      print("Failed to register user: $e");
    }
  }

}
