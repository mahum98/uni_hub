import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:uni_hub/components/user.dart';

class Event {
  static const List<String> allowedEventTypes = [
    'Workshop',
    'Seminar',
    'Meetup',
    'Fair',
    'Competition',
    'Activity',
    /*'Conference',
    'Hackathon',
    'Guest Lecture',
    'Orientation',
    'Webinar',
    'Training',
    'Panel Discussion',
    'Exhibition',
    'Fundraiser',
    'Networking',
    'Social',
    'Cultural Festival',
    'Sports Event',
    'Awareness Campaign',
    'Q&A Session',
    'Debate',
    'Movie Screening',
    'Alumni Meetup',
    'Recruitment Drive',*/
    'Other',
  ];

  final String eventID;
  final String clubID;
  final String eventName;
  final String eventType;
  final String description;
  final List<String> tags;
  final String location;
  final Timestamp eventDate; // Now includes start time
  final Timestamp endDate; // Now includes end time
  final bool isAllDay;
  final bool isPublic;
  final String postedBy;
  final Timestamp postedAt;
  final String? link;
  final bool happened;
  final String eventImgUrl;
  final List<Map<String, dynamic>>? registrationForm;
  final int? registrationLimit;
  final String? qrCode;
  final int duration; // Stored duration in hours
  final bool isIndoor;
  final int attendance;

  Event({
    required this.eventID,
    required this.clubID,
    required this.eventName,
    required this.eventType,
    required this.description,
    required this.tags,
    required this.location,
    required this.eventDate,
    required this.endDate,
    required this.isAllDay,
    required this.isPublic,
    required this.postedBy,
    required this.postedAt,
    this.link,
    required this.happened,
    this.eventImgUrl = "no image",
    this.registrationForm,
    this.registrationLimit,
    this.qrCode,
    required this.duration,
    required this.isIndoor,
    this.attendance = 0,
  }) /*: assert(
          allowedEventTypes.contains(eventType),
          'Invalid event type. Allowed types: $allowedEventTypes',
        )*/
  ;

  Map<String, dynamic> toMap() {
    return {
      'eventID': eventID,
      'clubID': clubID,
      'eventName': eventName,
      'eventType': eventType,
      'description': description,
      'tags': tags,
      'location': location,
      'eventDate': eventDate,
      'endDate': endDate,
      'isAllDay': isAllDay,
      'isPublic': isPublic,
      'postedBy': postedBy,
      'postedAt': postedAt,
      'link': link,
      'happened': happened,
      'eventImgUrl': eventImgUrl,
      'registrationForm': registrationForm,
      'registrationLimit': registrationLimit,
      'qrCode': qrCode,
      'duration': duration,
      'isIndoor': isIndoor,
      'attendance': attendance,
    };
  }

  factory Event.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    return Event(
      eventID: doc.id,
      clubID: data['clubID'] ?? '',
      eventName: data['eventName'] ?? 'Unnamed Event',
      eventType: data['eventType'] ?? 'Unknown',
      description: data['description'] ?? '',
      tags: List<String>.from(data['tags'] ?? []),
      location: data['location'] ?? 'TBA',
      eventDate: data['eventDate'] ?? Timestamp.now(),
      endDate: data['endDate'] ?? data['eventDate'] ?? Timestamp.now(),
      isAllDay: data['isAllDay'] ?? false,
      isPublic: data['isPublic'] ?? false,
      postedBy: data['postedBy'] ?? '',
      postedAt: data['postedAt'] ?? Timestamp.now(),
      link: data['link'],
      happened: data['happened'] ?? false,
      eventImgUrl: data['eventImgUrl'] ?? "no image",
      registrationForm: (data['registrationForm'] as List<dynamic>?)
          ?.cast<Map<String, dynamic>>(),
      registrationLimit: data['registrationLimit'],
      qrCode: data['qrCode'],
      duration: data['duration'] ?? 2,
      // Default to 2 hours if missing
      isIndoor: data['isIndoor'] ?? false,
      attendance: data['attendance'] ?? 0,
    );
  }
}

class EventCollection {
  final CollectionReference eventsRef =
      FirebaseFirestore.instance.collection('events');

  // Add new event with a specific eventId
  Future<String> addEvent(Event event) async {
    try {
      final eventId = eventsRef.doc().id; // Generate a unique ID
      await eventsRef.doc(eventId).set(event.toMap()..['eventID'] = eventId);
      print("Event added successfully with ID: $eventId");
      return eventId;
    } catch (e) {
      print("Failed to add event: $e");
      throw Exception('Failed to add event: $e');
    }
  }

  // Remove event by ID from Firestore
  Future<void> removeEvent(String eventId) async {
    try {
      await eventsRef.doc(eventId).delete();
      print("Event removed successfully with ID: $eventId");
    } catch (e) {
      print("Failed to remove event: $e");
      throw Exception('Failed to remove event: $e');
    }
  }

  // Update existing event by ID
  Future<void> updateEvent(String eventId, Event updatedEvent) async {
    try {
      await eventsRef.doc(eventId).update(updatedEvent.toMap());
      print("Event updated successfully with ID: $eventId");
    } catch (e) {
      print("Failed to update event: $e");
      throw Exception('Failed to update event: $e');
    }
  }

  // Fetch a single event by its ID
  Future<Event?> getEventById(String eventId) async {
    try {
      final doc = await eventsRef.doc(eventId).get();
      if (doc.exists) {
        return Event.fromFirestore(doc);
      } else {
        print("No event found with the given ID: $eventId");
        return null;
      }
    } catch (e) {
      print("Failed to fetch event: $e");
      throw Exception('Failed to fetch event: $e');
    }
  }

  // Fetch all events
  Future<List<Event>> getAllEvents() async {
    try {
      final querySnapshot = await eventsRef.get();
      return querySnapshot.docs.map((doc) => Event.fromFirestore(doc)).toList();
    } catch (e) {
      print("Failed to fetch events: $e");
      throw Exception('Failed to fetch events: $e');
    }
  }

  // Fetch events by clubID
  Future<List<Event>> getEventsByClub(String clubID) async {
    try {
      final querySnapshot =
          await eventsRef.where('clubID', isEqualTo: clubID).get();
      return querySnapshot.docs.map((doc) => Event.fromFirestore(doc)).toList();
    } catch (e) {
      print("Failed to fetch events by club: $e");
      throw Exception('Failed to fetch events by club: $e');
    }
  }

  // Submit registration request with answers and status
  Future<void> submitRegistrationRequest(String eventId, String userId,
      String userName, Map<String, dynamic> answers) async {
    try {
      if (!await hasSpaceForRegistration(eventId)) {
        throw Exception("Registration limit reached for event $eventId");
      }

      await eventsRef
          .doc(eventId)
          .collection('registrationRequests')
          .doc(userId)
          .set({
        'userId': userId,
        'userName': userName,
        'answers': answers,
        'status': 'pending',
        'submittedAt': FieldValue.serverTimestamp(),
      });
      print("Registration request submitted successfully for user $userId!");
    } catch (e) {
      print("Failed to submit registration request for event $eventId: $e");
      throw Exception('Failed to submit registration request: $e');
    }
  }

  // Check if there is space for registration
  Future<bool> hasSpaceForRegistration(String eventId) async {
    try {
      final eventDoc = await eventsRef.doc(eventId).get();
      if (!eventDoc.exists) {
        print("Event not found: $eventId");
        return false;
      }

      final data = eventDoc.data() as Map<String, dynamic>;
      final registrationLimit = data['registrationLimit'] as int?;
      if (registrationLimit == null) return true; // No limit

      final registeredCount = await eventsRef
          .doc(eventId)
          .collection('registeredUsers')
          .get()
          .then((snapshot) => snapshot.size);

      return registeredCount < registrationLimit;
    } catch (e) {
      print("Error checking space for registration for event $eventId: $e");
      return false;
    }
  }

  // Register user to event and add to calendar
  Future<void> registerUserToEvent(
      String eventId, String userId, String userName) async {
    try {
      if (!await hasSpaceForRegistration(eventId)) {
        throw Exception("Registration limit reached for event $eventId!");
      }

      await eventsRef
          .doc(eventId)
          .collection('registeredUsers')
          .doc(userId)
          .set({
        'userId': userId,
        'userName': userName,
        'registeredAt': FieldValue.serverTimestamp(),
        'attended': false,
      });

      final eventDoc = await eventsRef.doc(eventId).get();
      if (eventDoc.exists) {
        final event = Event.fromFirestore(eventDoc);
        await StudentUsersCollection().addEventToUserCalendar(userId, event);
        print(
            "User $userId registered and event $eventId added to calendar successfully!");
      } else {
        print("Event not found: $eventId");
      }
    } catch (e) {
      print("Failed to register user $userId for event $eventId: $e");
      throw Exception('Failed to register user: $e');
    }
  }

  // Update registration limit for an event
  Future<void> updateRegistrationLimit(String eventId, int? newLimit) async {
    try {
      await eventsRef.doc(eventId).update({'registrationLimit': newLimit});
      print("Registration limit updated successfully for event $eventId!");
    } catch (e) {
      print("Failed to update registration limit for event $eventId: $e");
      throw Exception('Failed to update registration limit: $e');
    }
  }

  Future<void> approveRequest(
      String eventId, String userId, String userName) async {
    try {
      await registerUserToEvent(eventId, userId, userName);
      await eventsRef
          .doc(eventId)
          .collection('registrationRequests')
          .doc(userId)
          .delete();
      print("Request approved for user $userId for event $eventId!");
    } catch (e) {
      print("Failed to approve request for user $userId: $e");
      throw Exception('Failed to approve request: $e');
    }
  }

  // Reject a registration request
  Future<void> rejectRequest(String eventId, String userId) async {
    try {
      await eventsRef
          .doc(eventId)
          .collection('registrationRequests')
          .doc(userId)
          .update({'status': 'rejected'});
      print("Request rejected for user $userId for event $eventId!");
    } catch (e) {
      print("Failed to reject request for user $userId: $e");
      throw Exception('Failed to reject request: $e');
    }
  }

  Future<bool> isUserAlreadyRegisteredOrRequested(
      String userId, Event event) async {
    try {
      // Check if the user is already registered
      final registeredSnapshot = await eventsRef
          .doc(event.eventID)
          .collection('registeredUsers')
          .doc(userId)
          .get();
      if (registeredSnapshot.exists) return true;

      // Check if the user has already submitted a registration request
      final requestSnapshot = await eventsRef
          .doc(event.eventID)
          .collection('registrationRequests')
          .doc(userId)
          .get();
      if (requestSnapshot.exists) {
        final status = (requestSnapshot.data()
            as Map<String, dynamic>)['status'] as String;
        return status == 'pending' || status == 'approved';
      }

      return false; // User has neither registered nor submitted a request
    } catch (e) {
      print("Error checking registration status for user $userId: $e");
      throw Exception('Error checking registration status: $e');
    }
  }

  // Method to update 'happened' field for all the events that have passed
  Future<void> updateEventStatus() async {
    try {
      QuerySnapshot querySnapshot =
          await eventsRef.where('happened', isEqualTo: false).get();

      for (var doc in querySnapshot.docs) {
        Event event = Event.fromFirestore(doc);
        DateTime now = DateTime.now();

        if (event.isAllDay) {
          if (now.isAfter(event.eventDate.toDate())) {
            await eventsRef.doc(doc.id).update({'happened': true});
            print("All-day event '${event.eventName}' marked as happened.");
          }
        } else if (now.isAfter(event.endDate.toDate())) {
          await eventsRef.doc(doc.id).update({'happened': true});
          print("Time-based event '${event.eventName}' marked as happened.");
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

  // Method to increment the attendance count for an event
  Future<void> incrementAttendance(String eventId) async {
    try {
      await FirebaseFirestore.instance.runTransaction((transaction) async {
        DocumentSnapshot snapshot =
            await transaction.get(eventsRef.doc(eventId));
        int currentAttendance = snapshot['attendance'] ?? 0;
        transaction.update(
            eventsRef.doc(eventId), {'attendance': currentAttendance + 1});
      });
    } catch (e) {
      print("Failed to increment attendance: $e");
      throw Exception('Failed to increment attendance: $e');
    }
  }

  // Submit feedback for an event (store directly in Firestore)
  Future<void> submitFeedback(
    String eventId,
    String userId,
    int rating,
    String organizationRating,
    String? comment,
  ) async {
    try {
      // Validate input
      if (rating < 1 || rating > 5) {
        throw Exception('Rating must be between 1 and 5');
      }
      if (!['Yes', 'Somewhat', 'No'].contains(organizationRating)) {
        throw Exception('Invalid organization rating');
      }
      if (comment != null && comment.length > 200) {
        throw Exception('Comment must be 200 characters or less');
      }

      // Check event exists and has happened
      final eventDoc = await eventsRef.doc(eventId).get();
      if (!eventDoc.exists) {
        throw Exception('Event $eventId does not exist');
      }
      if (!(eventDoc.data() as Map<String, dynamic>)['happened']) {
        throw Exception('Event $eventId has not yet happened');
      }

      // Check if user is in registeredUsers
      final registeredUsersDoc = await eventsRef
          .doc(eventId)
          .collection('registeredUsers')
          .doc(userId)
          .get();
      if (!registeredUsersDoc.exists) {
        throw Exception('User $userId is not registered for event $eventId');
      }

      // Check for existing feedback
      final feedbackSnapshot = await eventsRef
          .doc(eventId)
          .collection('Feedback')
          .where('userID', isEqualTo: userId)
          .limit(1)
          .get();
      if (feedbackSnapshot.docs.isNotEmpty) {
        throw Exception(
            'User $userId has already submitted feedback for event $eventId');
      }

      // Save feedback with pending analysis
      final feedbackData = {
        'userID': userId,
        'rating': rating,
        'organizationRating': organizationRating,
        'comment': comment ?? '',
        'commentLabel': 'pending', // To be updated after analysis
        'timestamp': FieldValue.serverTimestamp(),
        'isFlagged': 'pending', // To be updated after analysis
      };

      await eventsRef
          .doc(eventId)
          .collection('feedback')
          .doc(userId)
          .set(feedbackData);
      print("Feedback submitted for event $eventId by user $userId");
    } catch (e) {
      print("Failed to submit feedback: $e");
      throw Exception('Failed to submit feedback: $e');
    }
  }

  // Fetch all feedback for an event
  Future<List<Map<String, dynamic>>> getFeedbackForEvent(String eventId) async {
    try {
      final querySnapshot = await eventsRef
          .doc(eventId)
          .collection('feedback')
          .orderBy('timestamp', descending: true)
          .get();
      return querySnapshot.docs
          .map((doc) => {
                'feedbackID': doc.id,
                ...doc.data(),
              })
          .toList();
    } catch (e) {
      print("Failed to fetch feedback for event $eventId: $e");
      throw Exception('Failed to fetch feedback: $e');
    }
  }

  // Update feedback after analysis
  Future<void> updateFeedbackAnalysis(
    String eventId,
    String feedbackId,
    String commentLabel,
    bool isFlagged,
  ) async {
    try {
      final feedbackRef =
          eventsRef.doc(eventId).collection('feedback').doc(feedbackId);
      if (!(await feedbackRef.get()).exists) {
        throw Exception(
            'Feedback $feedbackId does not exist for event $eventId');
      }

      await feedbackRef.update({
        'commentLabel': commentLabel,
        'isFlagged': isFlagged,
      });
      print("Feedback $feedbackId analysis updated for event $eventId");
    } catch (e) {
      print("Failed to update feedback analysis: $e");
      throw Exception('Failed to update feedback analysis: $e');
    }
  }

  // Delete feedback
  Future<void> deleteFeedback(String eventId, String feedbackId) async {
    try {
      final feedbackRef =
          eventsRef.doc(eventId).collection('feedback').doc(feedbackId);
      if (!(await feedbackRef.get()).exists) {
        throw Exception(
            'Feedback $feedbackId does not exist for event $eventId');
      }
      await feedbackRef.delete();
      print("Feedback $feedbackId deleted for event $eventId");
    } catch (e) {
      print("Failed to delete feedback: $e");
      throw Exception('Failed to delete feedback: $e');
    }
  }

  // Flag feedback for moderation
  Future<void> flagFeedback(
    String eventId,
    String feedbackId,
    String reporterId,
    String description,
  ) async {
    try {
      final feedbackRef =
          eventsRef.doc(eventId).collection('feedback').doc(feedbackId);
      if (!(await feedbackRef.get()).exists) {
        throw Exception(
            'Feedback $feedbackId does not exist for event $eventId');
      }

      await feedbackRef.update({'isFlagged': true});

      await FirebaseFirestore.instance.collection('reports').doc().set({
        'reporterID': reporterId,
        'targetID': feedbackId,
        'targetType': 'feedback',
        'eventID': eventId,
        'description': description,
        'timestamp': FieldValue.serverTimestamp(),
      });
      print("Feedback $feedbackId flagged for event $eventId");
    } catch (e) {
      print("Failed to flag feedback: $e");
      throw Exception('Failed to flag feedback: $e');
    }
  }

  unregisterUserFromEvent(String eventID, String userId) {
    // TODO: undo registration
  }

//
// Future<int> predictAttendance() async {
//   final firestore = FirebaseFirestore.instance;
//
//   // Fetch events
//   final eventsSnapshot = await firestore.collection('events').get();
//   final events = eventsSnapshot.docs.map((doc) => doc.data()).toList();
//
//   // Fetch users
//   final usersSnapshot = await firestore.collection('users').get();
//   final users = usersSnapshot.docs.map((doc) => doc.data()).toList();
//
//   // Fetch semester calendar
//   final calendarSnapshot =
//       await firestore.collection('semester_calendar').get();
//   final semesterCalendar = calendarSnapshot.docs.isNotEmpty
//       ? calendarSnapshot.docs.first.data()
//       : {"holidays": [], "examPeriods": []};
//
//   // The event to predict
//   final eventData = {
//     "eventDate": "2025-04-07T00:00:00Z",
//     "startTime": "2025-04-07T14:00:00Z",
//     "duration": 2,
//     "eventType": "Workshop",
//     "indoorOutdoor": true
//   };
//
//   // Combine data to send to backend
//   final payload = {
//     "eventData": eventData,
//     "events": events,
//     "users": users,
//     "semester_calendar": semesterCalendar,
//   };
//
//   // Send to backend
//   final response = await http.post(
//     Uri.parse('http://localhost:5000/predict_attendance'),
//     headers: {'Content-Type': 'application/json'},
//     body: jsonEncode(payload),
//   );
//
//   if (response.statusCode == 200) {
//     final data = jsonDecode(response.body);
//     return data['predictedAttendance'];
//   } else {
//     throw Exception('Failed to predict attendance: ${response.body}');
//   }
// }
}
