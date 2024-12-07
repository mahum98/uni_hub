import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'dart:io';

class Data {
  static const List<String> availableInterests = [
    'Sports',
    'Music',
    'Photography',
    'Tech',
    'Art',
    'Gaming',
    'Travel',
    'Food',
    'Reading',
  ];

  static const List<String> availableDepartments = [
    'Computer Science',
    'Art and Design',
    'Business Studies',
    'Electrical and Mechanical Engineering',
    'Physics',
    'Chemistry',
    'Biological and Environmental Sciences',
    'Psychology',
    'Mathematics',
    'Education',
  ];
}

class StudentUser {
  final String userID;
  final String email;
  final String username;
  final String profilePicture;
  final String userRole;
  final int friendCount;
  final String department;
  final String about;
  List interests;

  StudentUser({
    required this.userID,
    required this.email,
    required this.username,
    required this.profilePicture,
    this.userRole = 'student',
    this.friendCount = 0,
    this.department = 'not specified',
    this.about = 'hello there!',
    required this.interests,
  });

  // Factory method to create a User instance from Firestore document
  factory StudentUser.fromFirestore(Map<String, dynamic> data, String id) {
    return StudentUser(
      userID: id, // Ensure ID is passed from Firestore document ID
      email: data['email'] ?? '', // Provide default empty string if null
      username: data['username'] ?? 'Unknown User', // Provide default value
      profilePicture:
          data['profilePicture'] ?? '', // Provide default empty string
      userRole: data['userRole'] ?? 'student', // Default to 'student'
      friendCount: data['friendCount'] ?? 0, // Default to 0 if null
      department: data['department'] ?? 'not specified', // Default if null
      about: data['about'] ?? 'hello there!', // Default if null
      interests: data['interests'] ?? [], // Default to empty list
    );
  }

  // Method to convert User instance to Firestore data format
  Map<String, dynamic> toFirestore() {
    return {
      'userID': userID,
      'email': email,
      'username': username,
      'profilePicture': profilePicture,
      'userRole': userRole,
      'friendCount': friendCount,
      'department': department,
      'about': about,
      'interests': interests
    };
  }
}

class StudentUsersCollection {
  final CollectionReference usersCollection =
      FirebaseFirestore.instance.collection('users');

  Future<String> getUsername(String userId) async {
    final userDoc = await usersCollection.doc(userId).get();
    final data = userDoc.data() as Map<String, dynamic>?; // Explicit casting
    final username = data?['username'];
    return username;
  }

  Future<String> getFcmToken(String userId) async {
    final userDoc = await usersCollection.doc(userId).get();
    final data = userDoc.data() as Map<String, dynamic>?; // Explicit casting
    final token = data?['fcmToken'];
    return token;
  }

  // Fetches current user's details using FirebaseAuth
  Future<Map<String, String>> getCurrentUserDetails() async {
    final user = FirebaseAuth.instance.currentUser;

    if (user == null) {
      throw Exception("No user is currently signed in!");
    }

    final userDoc = await usersCollection.doc(user.uid).get();

    if (!userDoc.exists) {
      throw Exception("User document not found in Firestore!");
    }

    final userData = userDoc.data() as Map<String, dynamic>;

    return {
      'userId': user.uid,
      'username': userData['username'] ?? '',
      'email': user.email ?? '',
      'userRole': userData['userRole'] ?? 'student',
    };
  }

  // Checks if the email exists in usersCollection
  Future<bool> isEmailInUsersCollection({required String email}) async {
    QuerySnapshot querySnapshot =
        await usersCollection.where("email", isEqualTo: email).get();
    return querySnapshot.docs.isNotEmpty;
  }

  // Checks if the username exists in usersCollection
  Future<bool> isUsernameInUsersCollection({required String username}) async {
    QuerySnapshot querySnapshot =
        await usersCollection.where("username", isEqualTo: username).get();
    return querySnapshot.docs.isNotEmpty;
  }

  // Updates the user's profile avatar in Firestore
  Future<void> updatePfp(String userId, String profilePicture) async {
    try {
      await usersCollection.doc(userId).update({
        "profilePicture": profilePicture,
      });
      print("User profile picture updated successfully in Firestore.");
    } catch (e) {
      print("Error updating user profile picture: $e");
    }
  }

  // // Uploads profile picture to Firebase Storage and returns the download URL
  // Future<String> uploadProfilePicture(File image) async {
  //   try {
  //     final storageRef = FirebaseStorage.instance
  //         .ref()
  //         .child('profile_pics/${image.uri.pathSegments.last}');
  //     final uploadTask = storageRef.putFile(image);
  //     final snapshot = await uploadTask.whenComplete(() => null);
  //     final downloadUrl = await snapshot.ref.getDownloadURL();
  //     return downloadUrl;
  //   } catch (e) {
  //     print("Error uploading profile picture: $e");
  //     rethrow;
  //   }
  // }

  //search user
  Future<List<StudentUser>> searchByUsername(String query) async {
    List<StudentUser> users = [];
    try {
      var snapshot = await usersCollection
          .where('username', isGreaterThanOrEqualTo: query)
          .where('username', isLessThanOrEqualTo: query + '\uf8ff')
          .get();

      for (var doc in snapshot.docs) {
        final data = doc.data() as Map<String, dynamic>?; // Explicit cast
        if (data != null) {
          users.add(StudentUser.fromFirestore(data, doc.id));
        }
      }
    } catch (e) {
      print('Error fetching users: $e');
    }
    return users;
  }

  // Register user to the event
  Future<void> registerUserToEvent(
      String eventID, String userID, Map<String, dynamic> eventData) async {
    try {
      // Fetch the user's document reference
      DocumentReference userDocRef = usersCollection.doc(userID);

      // Extract necessary event details
      final eventDateTime = eventData['eventDateTime'] ??
          DateTime.now()
              .toIso8601String(); // Assuming the eventDateTime is stored in event data
      final happened =
          eventData['happened'] ?? false; // Default 'false' if not found

      // Store the event registration in the "registeredEvents" subcollection
      await userDocRef.collection('registeredEvents').doc(eventID).set({
        'registeredAt':
            DateTime.now().toIso8601String(), // Store registration time
        'eventDateTime': eventDateTime, // Store event's date and time
        'happened': happened, // Store whether the event has happened
      });

      print("User successfully registered to event in subcollection!");
    } catch (e) {
      print("Error registering user to event in subcollection: $e");
      throw e;
    }
  }

  // Method to get all document IDs from the registeredEvents subcollection
  Future<List<String>> getRegisteredEventIds(String userId) async {
    try {
      // Path to the registeredEvents subcollection for the given user
      CollectionReference registeredEventsRef =
          usersCollection.doc(userId).collection('registeredEvents');

      // Get all documents in the subcollection
      QuerySnapshot querySnapshot = await registeredEventsRef.get();

      // Extract and return document IDs
      List<String> eventIds = querySnapshot.docs.map((doc) => doc.id).toList();
      return eventIds;
    } catch (e) {
      print('Error getting registered event IDs: $e');
      return [];
    }
  }

  // Method to update about and department fields for a specific user
  Future<void> updateUserAbout({
    required String userId,
    required String about,
  }) async {
    try {
      await usersCollection.doc(userId).update({
        "about": about,
      });
    } catch (e) {
      print("Error updating about: $e");
    }
  }

  Future<void> updateUserDepartment({
    required String userId,
    required String department,
  }) async {
    try {
      await usersCollection.doc(userId).update({
        "department": department,
      });
    } catch (e) {
      print("Error updating about and department: $e");
    }
  }

  Future<void> updateInterests({
    required String userId,
    required List interests,
  }) async {
    try {
      await usersCollection.doc(userId).update({
        "interests": interests,
      });
    } catch (e) {
      print("Error updating interests: $e");
    }
  }

  //add user to db
  Future<void> addUserInfo({
    required String userId,
    required String userEmail,
    required String userName,
    required String userRole,
    required String profilePicture,
    required int friendCount,
    required String department,
    required String about,
    required List interests,
  }) async {
    try {
      await usersCollection.doc(userId).set({
        "email": userEmail,
        "username": userName,
        "profilePicture": profilePicture,
        "userRole": userRole,
        "friendCount": friendCount,
        "department": department,
        "about": about,
        "interests": interests,
      });
    } catch (e) {
      print("Error adding user info: $e");
    }
  }

  Future<void> updateUserRoleToAdmin(String userId) async {
    try {
      await usersCollection.doc(userId).update({
        "userRole": "admin",
      });
      print("User role updated to 'admin'.");
    } catch (e) {
      print("Error updating user role to 'admin': $e");
    }
  }

  Future<void> updateUserRoleToClubMember(String userId) async {
    try {
      await usersCollection.doc(userId).update({
        "userRole": "clubMember",
      });
      print("User role updated to 'clubMember'.");
    } catch (e) {
      print("Error updating user role to 'clubMember': $e");
    }
  }
}
