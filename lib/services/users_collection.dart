import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'dart:io';

class UsersCollection {
  final CollectionReference usersCollection = FirebaseFirestore.instance.collection('users');

  // Checks if the email exists in usersCollection
  Future<bool> isEmailInUsersCollection({required String email}) async {
    QuerySnapshot querySnapshot = await usersCollection.where("email", isEqualTo: email).get();
    return querySnapshot.docs.isNotEmpty;
  }

  // Checks if the username exists in usersCollection
  Future<bool> isUsernameInUsersCollection({required String username}) async {
    QuerySnapshot querySnapshot = await usersCollection.where("username", isEqualTo: username).get();
    return querySnapshot.docs.isNotEmpty;
  }

  // Updates the user's profile picture in Firestore
  Future<void> updateUserProfile(String userId, String profilePicture) async {
    try {
      await usersCollection.doc(userId).update({
        "profilePicture": profilePicture,
      });
    } catch (e) {
      print("Error updating user profile picture: $e");
    }
  }

  // Uploads profile picture to Firebase Storage and returns the download URL
  Future<String> uploadProfilePicture(File image) async {
    try {
      final storageRef = FirebaseStorage.instance.ref().child('profile_pics/${image.uri.pathSegments.last}');
      final uploadTask = storageRef.putFile(image);
      final snapshot = await uploadTask.whenComplete(() => null);
      final downloadUrl = await snapshot.ref.getDownloadURL();
      return downloadUrl;
    } catch (e) {
      print("Error uploading profile picture: $e");
      rethrow;
    }
  }

  // Searches for users by username
  Future<List<Map<String, dynamic>>> searchByUsername(String query) async {
    List<Map<String, dynamic>> users = [];
    try {
      var snapshot = await usersCollection
          .where('username', isGreaterThanOrEqualTo: query)
          .where('username', isLessThanOrEqualTo: query + '\uf8ff')
          .get();

      for (var doc in snapshot.docs) {
        users.add({
          'id': doc.id,
          'username': doc['username'],
          'email': doc['email'],
          'about': doc['about'],
          'userRole': doc['userRole'] ?? 'student',
          'profilePicture': doc['profilePicture'] ?? 'assets/avatar.png',
          'friendCount': doc['friendCount'] ?? 0,
        });
      }
    } catch (e) {
      print('Error fetching users: $e');
    }
    return users;
  }
  // Updates the user's about and department fields in Firestore
  Future<void> updateUserAboutAndDepartment({
    required String userId,
    required String about,
    required String department,
  }) async {
    try {
      await usersCollection.doc(userId).update({
        "about": about,
        "department": department,
      });
    } catch (e) {
      print("Error updating about and department: $e");
    }
  }


  // Adds user information to Firestore
  Future<void> addUserInfo({
    required String userId,
    required String userEmail,
    required String userName,
    required String profilePicture,
    required String userRole,
    required int friendCount,
    required String about,
  }) async {
    try {
      await usersCollection.doc(userId).set({
        "email": userEmail,
        "username": userName,
        "profilePicture": profilePicture,
        "userRole": userRole,
        "about":about,
        "friendCount": friendCount,
      });
    } catch (e) {
      print("Error adding user info: $e");
    }
  }
}

