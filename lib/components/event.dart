import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:uni_hub/components/user.dart';

class Event {
  static const List<String> allowedEventTypes = [
    'Workshop',
    'Seminar',
    'Meetup',
    'Competition',
    'Other',
  ];

  final String eventID;
  final String clubID;
  final String description;
  final Timestamp eventDate; // Start date
  final Timestamp? endDate; // New field for multi-day events
  final Timestamp? startTime;
  final Timestamp? endTime;
  final bool isAllDay;
  final String eventName;
  final String eventType;
  final bool isPublic;
  final String location;
  final Timestamp postedAt;
  final String postedBy;
  final String? link;
  final bool happened;
  final String eventImgUrl;
  final List<Map<String, dynamic>>? registrationForm;
  final int? registrationLimit;

  Event({
    required this.eventID,
    required this.clubID,
    required this.description,
    required this.eventDate,
    this.endDate,
    this.startTime,
    this.endTime,
    required this.isAllDay,
    required this.eventName,
    required this.eventType,
    required this.isPublic,
    required this.location,
    required this.postedAt,
    required this.postedBy,
    this.link,
    required this.happened,
    required this.eventImgUrl,
    this.registrationForm,
    this.registrationLimit,
  }) : assert(
          allowedEventTypes.contains(eventType),
          'Invalid event type. Allowed types: $allowedEventTypes',
        );

  factory Event.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>? ?? {};
    return Event(
      eventID: doc.id,
      clubID: data['clubID'] ?? '',
      description: data['description'] ?? '',
      eventDate: data['eventDate'] as Timestamp? ?? Timestamp.now(),
      endDate: data['endDate'] as Timestamp?,
      startTime: data['startTime'] as Timestamp?,
      endTime: data['endTime'] as Timestamp?,
      isAllDay: data['isAllDay'] as bool? ?? false,
      eventName: data['eventName'] ?? '',
      eventType: allowedEventTypes.contains(data['eventType'])
          ? data['eventType']
          : 'Other',
      isPublic: data['isPublic'] as bool? ?? false,
      location: data['location'] ?? '',
      postedAt: data['postedAt'] as Timestamp? ?? Timestamp.now(),
      postedBy: data['postedBy'] ?? '',
      link: data['link'] as String?,
      happened: data['happened'] as bool? ?? false,
      eventImgUrl: data['eventImageUrl'] ?? "no image",
      registrationForm: (data['registrationForm'] as List<dynamic>?)
          ?.map((e) => Map<String, dynamic>.from(e))
          .toList(),
      registrationLimit: data['registrationLimit'],
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'clubID': clubID,
      'description': description,
      'eventDate': eventDate,
      'endDate': endDate,
      'startTime': startTime,
      'endTime': endTime,
      'isAllDay': isAllDay,
      'eventName': eventName,
      'eventType': eventType,
      'isPublic': isPublic,
      'location': location,
      'postedAt': postedAt,
      'postedBy': postedBy,
      'link': link,
      'happened': happened,
      'eventImgUrl': eventImgUrl,
      'registrationForm': registrationForm,
      'registrationLimit': registrationLimit,
    };
  }
}

class EventCollection {
  final CollectionReference eventsRef =
      FirebaseFirestore.instance.collection('events');

  // Add new event
  Future<void> addEvent(Event event) async {
    try {
      await eventsRef.add(event.toMap());
      print("Event added successfully!");
    } catch (e) {
      print("Failed to add event: $e");
    }
  }

  //Remove event by ID from Firestore
  Future<void> removeEvent(String eventId) async {
    try {
      await eventsRef.doc(eventId).delete();
      print("Event removed successfully!");
    } catch (e) {
      print("Failed to remove event: $e");
    }
  }

  //Update existing event by ID
  Future<void> updateEvent(String eventId, Event updatedEvent) async {
    try {
      await eventsRef.doc(eventId).update(updatedEvent.toMap());
      print("Event updated successfully!");
    } catch (e) {
      print("Failed to update event: $e");
    }
  }

  //Fetch a single event by its ID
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

  //Fetch all events
  Future<List<Event>> getAllEvents() async {
    try {
      QuerySnapshot querySnapshot = await eventsRef.get();
      return querySnapshot.docs.map((doc) => Event.fromFirestore(doc)).toList();
    } catch (e) {
      print("Failed to fetch events: $e");
      return [];
    }
  }

  //Fetch events by clubID
  Future<List<Event>> getEventsByClub(String clubID) async {
    try {
      QuerySnapshot querySnapshot =
          await eventsRef.where('clubID', isEqualTo: clubID).get();
      return querySnapshot.docs.map((doc) => Event.fromFirestore(doc)).toList();
    } catch (e) {
      print("Failed to fetch events by club: $e");
      return [];
    }
  }

  Future<void> submitRegistrationRequest(String eventID, String userID,
      String userName, Map<String, dynamic> answers) async {
    try {
      if (!await hasSpaceForRegistration(eventID)) {
        print(
            "Registration limit reached. Cannot submit a new registration request.");
        return;
      }

      await eventsRef
          .doc(eventID)
          .collection('registrationRequests')
          .doc(userID)
          .set({
        'userName': userName,
        'answers': answers,
        'requestedAt': FieldValue.serverTimestamp(),
        'status': 'pending',
      });

      print("Registration request submitted successfully!");
    } catch (e) {
      print("Failed to submit registration request: $e");
    }
  }

  Future<bool> hasSpaceForRegistration(String eventID) async {
    try {
      final eventDoc = eventsRef.doc(eventID);
      final eventSnapshot = await eventDoc.get();

      if (!eventSnapshot.exists) {
        print("Event not found!");
        return false;
      }

      final data = eventSnapshot.data() as Map<String, dynamic>;
      int? registrationLimit = data['registrationLimit'];
      final registeredCount = await eventDoc
          .collection('registeredUsers')
          .get()
          .then((snapshot) => snapshot.size);

      return registrationLimit == null || registeredCount < registrationLimit;
    } catch (e) {
      print("Error checking space for registration: $e");
      return false;
    }
  }

// Register a user for an event
  Future<void> registerUserToEvent(
      String eventID, String userID, String userName) async {
    try {
      if (!await hasSpaceForRegistration(eventID)) {
        print("Registration limit reached!");
        return;
      }

      // Add the user to the registeredUsers subcollection of the event
      await eventsRef
          .doc(eventID)
          .collection('registeredUsers')
          .doc(userID)
          .set({
        'userName': userName,
        'registeredAt': FieldValue.serverTimestamp(),
      });

      // Fetch the event details
      DocumentSnapshot eventDoc = await eventsRef.doc(eventID).get();
      if (eventDoc.exists) {
        final event = Event.fromFirestore(eventDoc);

        // Add the event to the user's calendar
        await StudentUsersCollection().addEventToUserCalendar(userID, event);

        print("User registered and event added to calendar successfully!");
      } else {
        print("Event not found!");
      }
    } catch (e) {
      print("Failed to register user: $e");
    }
  }

  // Update registration limit for an event
  Future<void> updateRegistrationLimit(String eventID, int? newLimit) async {
    try {
      await eventsRef.doc(eventID).update({'registrationLimit': newLimit});
      print("Registration limit updated successfully!");
    } catch (e) {
      print("Failed to update registration limit: $e");
    }
  }

  Future<void> approveRequest(
      String eventID, String userID, String userName) async {
    try {
      // Register the user for the event
      await registerUserToEvent(eventID, userID, userName);

      // Remove the request from registrationRequests
      await eventsRef
          .doc(eventID)
          .collection('registrationRequests')
          .doc(userID)
          .delete();

      print("Request approved and user registered successfully!");
    } catch (e) {
      print("Failed to approve request: $e");
    }
  }

  Future<void> rejectRequest(String eventID, String userID) async {
    try {
      await eventsRef
          .doc(eventID)
          .collection('registrationRequests')
          .doc(userID)
          .update({
        'status': 'rejected',
      });

      print("Request rejected successfully!");
    } catch (e) {
      print("Failed to reject request: $e");
    }
  }

  // Method to check if the user is already registered or has requested registration
  Future<bool> isUserAlreadyRegisteredOrRequested(
      String userID, Event event) async {
    try {
      // Check if the user is already registered
      final registeredSnapshot = await eventsRef
          .doc(event.eventID)
          .collection('registeredUsers')
          .doc(userID)
          .get();

      if (registeredSnapshot.exists) {
        return true;
      }

      // Check if the user has already submitted a registration request
      final requestSnapshot = await eventsRef
          .doc(event.eventID)
          .collection('registrationRequests')
          .doc(userID)
          .get();

      if (requestSnapshot.exists) {
        return true; // User has already submitted a request
      }

      return false; // User has neither registered nor submitted a request
    } catch (e) {
      print("Error checking registration status: $e");
      return false;
    }
  }

  // Method to update 'happened' field for all the events that have passed
  Future<void> updateEventStatus() async {
    try {
      // Fetch all events
      QuerySnapshot querySnapshot = await eventsRef.get();

      for (var doc in querySnapshot.docs) {
        Event event = Event.fromFirestore(doc);

        // Get the current date and time
        DateTime now = DateTime.now();

        // Check if the event is an all-day event and the date has passed
        if (event.isAllDay) {
          DateTime eventDate = event.eventDate.toDate();
          if (now.isAfter(eventDate)) {
            await eventsRef.doc(doc.id).update({'happened': true});
            print("All-day event '${event.eventName}' marked as happened.");
          }
        }

        // Check if the event is time-based and the end time has passed
        if (event.endTime != null) {
          DateTime endTime = event.endTime!.toDate();
          if (now.isAfter(endTime)) {
            await eventsRef.doc(doc.id).update({'happened': true});
            print("Time-based event '${event.eventName}' marked as happened.");
          }
        }
      }
    } catch (e) {
      print("Error updating happened status: $e");
    }
  }

  // Fetch events that have happened (where 'happened' is true)
  Future<List<Event>> getPastEvents() async {
    try {
      QuerySnapshot querySnapshot =
          await eventsRef.where('happened', isEqualTo: true).get();
      return querySnapshot.docs.map((doc) => Event.fromFirestore(doc)).toList();
    } catch (e) {
      print("Failed to fetch happened events: $e");
      return [];
    }
  }

  // Fetch events that have not happened (where 'happened' is false)
  Future<List<Event>> getUpcomingEvents() async {
    try {
      QuerySnapshot querySnapshot =
          await eventsRef.where('happened', isEqualTo: false).get();
      return querySnapshot.docs.map((doc) => Event.fromFirestore(doc)).toList();
    } catch (e) {
      print("Failed to fetch happened events: $e");
      return [];
    }
  }
}
