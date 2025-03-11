import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:uni_hub/components/user.dart';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';

class Event {
  static const List<String> allowedEventTypes = [
    'Workshop',
    'Seminar',
    'Meetup',
    'Fair',
    'Competition',
    'Entertainment',
    'Activity',
    'Other',
  ];

  final String eventID;
  final String clubID;
  final String description;
  final Timestamp eventDate; // Start date
  final Timestamp? endDate; // New field for multi-day events
  final Timestamp? startTime;
  final Timestamp? endTime;
  final int? duration;
  final bool isAllDay;
  final String eventName;
  final String eventType;
  final bool isPublic;
  final String location;
  final bool? isIndoor; // true = indoor, false = outdoor
  final Timestamp postedAt;
  final String postedBy;
  final String? link;
  final bool happened;
  final String eventImgUrl;
  final List<Map<String, dynamic>>? registrationForm;
  final int? registrationLimit;
  final String? qrCode;
  final int attendance; // New field for attendance count

  Event({
    required this.eventID,
    required this.clubID,
    required this.description,
    required this.eventDate,
    this.endDate,
    this.startTime,
    this.endTime,
    this.duration = 0,
    required this.isAllDay,
    required this.eventName,
    required this.eventType,
    required this.isPublic,
    required this.location,
    required this.isIndoor,
    required this.postedAt,
    required this.postedBy,
    this.link,
    required this.happened,
    required this.eventImgUrl,
    this.registrationForm,
    this.registrationLimit,
    this.qrCode,
    this.attendance = 0, // Default to 0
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
      duration: data['duration'] as int?,
      isAllDay: data['isAllDay'] as bool? ?? false,
      eventName: data['eventName'] ?? '',
      eventType: allowedEventTypes.contains(data['eventType'])
          ? data['eventType']
          : 'Other',
      isPublic: data['isPublic'] as bool? ?? false,
      location: data['location'] ?? '',
      isIndoor: data['isIndoor'] as bool?,
      postedAt: data['postedAt'] as Timestamp? ?? Timestamp.now(),
      postedBy: data['postedBy'] ?? '',
      link: data['link'] as String?,
      happened: data['happened'] as bool? ?? false,
      eventImgUrl: data['eventImageUrl'] ?? "no image",
      registrationForm: (data['registrationForm'] as List<dynamic>?)
          ?.map((e) => Map<String, dynamic>.from(e))
          .toList(),
      registrationLimit: data['registrationLimit'],
      qrCode: data['qrCode'] as String?,
      attendance: data['attendance'] as int? ?? 0, // Initialize attendance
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
      'duration': duration,
      'isAllDay': isAllDay,
      'eventName': eventName,
      'eventType': eventType,
      'isPublic': isPublic,
      'location': location,
      'isIndoor': isIndoor,
      'postedAt': postedAt,
      'postedBy': postedBy,
      'link': link,
      'happened': happened,
      'eventImgUrl': eventImgUrl,
      'registrationForm': registrationForm,
      'registrationLimit': registrationLimit,
      'qrCode': qrCode,
      'attendance': attendance, // Add attendance to map
    };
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

  // Approve a registration request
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

  // Method to check if the user is already registered or has requested registration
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
      // Fetch all events
      QuerySnapshot querySnapshot = await eventsRef.get();

      for (var doc in querySnapshot.docs) {
        Event event = Event.fromFirestore(doc);

        // Get the current date and time
        DateTime now = DateTime.now();

        // Check if the event is an all-day event and the date has passed
        if (event.isAllDay) {
          if (now.isAfter(event.eventDate.toDate())) {
            await eventsRef.doc(doc.id).update({'happened': true});
          }
        } else if (event.endTime != null && now.isAfter(event.endTime!.toDate())) {
          await eventsRef.doc(doc.id).update({'happened': true});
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
  Future<List<Event>> getUpcomingEvents(
      {int limit = 10, DocumentSnapshot? startAfter}) async {
    Query query = FirebaseFirestore.instance
        .collection('events')
        .where('happened', isEqualTo: false)
        .orderBy('postedAt', descending: true)
        .limit(limit);
    if (startAfter != null) {
      query = query.startAfterDocument(startAfter);
    }
    final snapshot = await query.get();
    return snapshot.docs.map((doc) => Event.fromFirestore(doc)).toList();
  }

  // Method to increment the attendance count for an event
  Future<void> incrementAttendance(String eventId) async {
    try {
      await FirebaseFirestore.instance.runTransaction((transaction) async {
        DocumentSnapshot snapshot = await transaction.get(eventsRef.doc(eventId));
        int currentAttendance = snapshot['attendance'] ?? 0;
        transaction.update(eventsRef.doc(eventId), {'attendance': currentAttendance + 1});
      });
    } catch (e) {
      print("Failed to increment attendance: $e");
      throw Exception('Failed to increment attendance: $e');
    }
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
