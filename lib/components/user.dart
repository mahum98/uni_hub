import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:intl/intl.dart';
import 'package:uni_hub/components/event.dart';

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
    'Literature',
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

  // final String userRole;
  final int friendCount;
  final String department;
  final String about;
  List interests;
  final int popularityScore;

  StudentUser({
    required this.userID,
    required this.email,
    required this.username,
    required this.profilePicture,
    //  this.userRole = 'student',
    this.friendCount = 0,
    this.department = 'not specified',
    this.about = 'hello there!',
    required this.interests,
    required this.popularityScore,
  });

  // Factory method to create a User instance from Firestore document
  factory StudentUser.fromFirestore(Map<String, dynamic> data, String id) {
    return StudentUser(
      userID: id,
      email: data['email'] ?? '',
      username: data['username'] ?? 'Unknown User',
      profilePicture: data['profilePicture'] ?? '',
      // userRole: data['userRole'] ?? 'student',
      friendCount: data['friendCount'] ?? 0,
      department: data['department'] ?? 'not specified',
      about: data['about'] ?? 'hello there!',
      interests: data['interests'] ?? [],
      popularityScore: data['popularityScore'] ?? 0,
    );
  }

  // Method to convert User instance to Firestore data format
  Map<String, dynamic> toFirestore() {
    return {
      'userID': userID,
      'email': email,
      'username': username,
      'profilePicture': profilePicture,
      //  'userRole': userRole,
      'friendCount': friendCount,
      'department': department,
      'about': about,
      'interests': interests,
      'popularityScore': popularityScore,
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

  Future<bool> isSuspended(String uid) async {
    final u = await usersCollection.doc(uid).get();
    return u['isSuspended'] ?? false;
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
      //  'userRole': userData['userRole'] ?? 'student',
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
  /*Future<List<StudentUser>> searchByUsername(String query) async {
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
  }*/
  Future<List<StudentUser>> searchByUsername(String query) async {
    if (query.isEmpty) return [];

    try {
      // Query using usernameLower (case-insensitive)
      final querySnapshot = await usersCollection
          .where('usernameLower', isGreaterThanOrEqualTo: query)
          .where('usernameLower', isLessThanOrEqualTo: '$query\uf8ff')
          .limit(20) // Limit results to improve performance
          .get();

      List<StudentUser> users = querySnapshot.docs.map((doc) {
        return StudentUser.fromFirestore(
            doc.data() as Map<String, dynamic>, doc.id);
      }).toList();

      // Fallback: If no results and usernameLower might not exist, query username
      if (users.isEmpty) {
        final fallbackSnapshot = await usersCollection
            .where('username', isGreaterThanOrEqualTo: query)
            .where('username', isLessThanOrEqualTo: '$query\uf8ff')
            .limit(20)
            .get();

        users = fallbackSnapshot.docs.map((doc) {
          return StudentUser.fromFirestore(
              doc.data() as Map<String, dynamic>, doc.id);
        }).toList();
      }

      return users;
    } catch (e) {
      print('Error searching users: $e');
      return [];
    }
  }

  /// Fetches the user document once and caches it for further operations.
  Future<StudentUser?> fetchUser(String userID) async {
    try {
      final userDocRef = await usersCollection.doc(userID).get();
      if (userDocRef.exists) {
        final userDoc = userDocRef.data() as Map<String, dynamic>;
        return StudentUser.fromFirestore(userDoc, userID);
      }
      return null;
    } catch (e) {
      print("Error fetching user document: $e");
      //throw e;
      return null;
    }
  }

  /// Registers a user to an event by adding the event ID to the `registeredEvents` array.
  Future<void> registerUserToEvent(String eventID, String userID) async {
    try {
      DocumentReference userDocRef = usersCollection.doc(userID);

      // Add the event ID to the registeredEvents array
      await userDocRef.update({
        'registeredEvents': FieldValue.arrayUnion([eventID])
      });

      print("Event ID successfully registered to user in array!");
    } on FirebaseException catch (e) {
      if (e.code == 'not-found') {
        print("User document does not exist. Cannot add event ID.");
      } else {
        print("Firebase error while registering event ID: $e");
        throw e;
      }
    } catch (e) {
      print("Unexpected error while registering event ID: $e");
      throw e;
    }
  }

  /// Fetches the registered event IDs for a specific user from a pre-fetched document.
  Future<List<String>> getRegisteredEventIDs(DocumentSnapshot? userDoc) async {
    try {
      if (userDoc == null) {
        print("User document is null. Cannot fetch registered events.");
        return [];
      }

      // Retrieve the `registeredEvents` array if it exists
      final data = userDoc.data() as Map<String, dynamic>?;
      if (data != null && data.containsKey('registeredEvents')) {
        List<dynamic> registeredEvents = data['registeredEvents'];
        // Convert to List<String> and return
        return List<String>.from(registeredEvents);
      } else {
        print("registeredEvents array does not exist for this user.");
        return [];
      }
    } catch (e) {
      print("Error fetching registered events: $e");
      throw e;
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
    //  required String userRole,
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
        //   "userRole": userRole,
        "friendCount": friendCount,
        "clubs": [],
        "department": department,
        "about": about,
        "interests": interests,
      });
    } catch (e) {
      print("Error adding user info: $e");
    }
  }

  /*Future<void> updateUserRoleToAdmin(String userId) async {
    try {
      await usersCollection.doc(userId).update({
        "userRole": "admin",
      });
      print("User role updated to 'admin'.");
    } catch (e) {
      print("Error updating user role to 'admin': $e");
    }
  }*/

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

  Future<List<StudentUser>> getAllUsers() async {
    List<StudentUser> users = [];
    try {
      QuerySnapshot querySnapshot = await usersCollection.get();
      users = querySnapshot.docs.map((doc) {
        final data = doc.data() as Map<String, dynamic>;
        return StudentUser.fromFirestore(data, doc.id);
      }).toList();

      print("Successfully fetched all users as objects.");
    } catch (e) {
      print("Error fetching all users: $e");
    }
    return users;
  }

  Future<StudentUser?> getUserDetails(String userID) async {
    try {
      DocumentSnapshot userDoc = await usersCollection.doc(userID).get();

      if (userDoc.exists) {
        final data = userDoc.data() as Map<String, dynamic>;
        return StudentUser.fromFirestore(data, userID);
      } else {
        print("User with ID $userID does not exist.");
        return null;
      }
    } catch (e) {
      print("Error fetching user details: $e");
      throw e;
    }
  }

  Future<void> deleteUser(String userID) async {
    try {
      await usersCollection.doc(userID).delete();
      print("User with ID $userID deleted successfully.");
    } catch (e) {
      print("Error deleting user: $e");
      throw e;
    }
  }

  Future<void> addEventToUserCalendar(String userID, Event event) async {
    try {
      await FirebaseFirestore.instance
          .collection('users')
          .doc(userID)
          .collection('calendar')
          .doc(event.eventID)
          .set({
        'eventName': event.eventName,
        'eventDate': event.eventDate,
        'eventTime': event.isAllDay
            ? "All Day"
            : "${DateFormat('HH:mm').format(event.eventDate.toDate())} - "
                "${DateFormat('HH:mm').format(event.endDate.toDate())}",
      });
      print("Event added to calendar.");
    } catch (e) {
      print("Error adding event to calendar: $e");
    }
  }

/*Future<void> addEventToUserCalendar(String userId, Event event) async {
    try {
      final callable =
          FirebaseFunctions.instance.httpsCallable('addEventToCalendar');
      final result = await callable.call({'eventId': event.eventID});
      print(result.data['message']);
    } catch (e) {
      print('Error calling addEventToCalendar: $e');
      Fluttertoast.showToast(msg: 'Failed to add event to calendar');
    }
  }*/
}
