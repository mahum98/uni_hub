import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:fluttertoast/fluttertoast.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

import '../appManagerPages/app_manager_home.dart';

class AppManagerAuth {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  // Login Method
  Future<void> managerLogin({
    required String email,
    required String password,
    required BuildContext context,
  }) async {
    try {
      // Attempt Firebase Authentication login
      UserCredential userCredential = await _auth.signInWithEmailAndPassword(
        email: email,
        password: password,
      );

      // Get user ID
      String userId = userCredential.user?.uid ?? '';

      // Check if user exists in the app managers collection
      DocumentSnapshot managerDoc = await _firestore
          .collection('appManagers')
          .doc(userId)
          .get();

      if (managerDoc.exists) {
        // Navigate to HomePage after successful login
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(builder: (_) => AppManagerHomePage()),
        );
      } else {
        // Log out the user if they are not an app manager
        await _auth.signOut();

        Fluttertoast.showToast(
          msg: 'Access denied',
          toastLength: Toast.LENGTH_LONG,
          backgroundColor: Colors.black,
          textColor: Colors.white,
          fontSize: 14.0,
        );
      }
    } on FirebaseAuthException catch (e) {
      String message = '';
      if (e.code == 'user-not-found') {
        message = 'No user found with this email.';
      } else if (e.code == 'wrong-password') {
        message = 'Incorrect password.';
      } else {
        message = 'An error occurred during login.';
      }

      // Displaying error message
      Fluttertoast.showToast(
        msg: message,
        toastLength: Toast.LENGTH_LONG,
        backgroundColor: Colors.black,
        textColor: Colors.white,
        fontSize: 14.0,
      );
    } catch (e) {
      Fluttertoast.showToast(
        msg: 'An unexpected error occurred.',
        toastLength: Toast.LENGTH_LONG,
      );
    }
  }
  // Method to get the current user's ID
  Future<String?> getCurrentUserId() async {
    try {
      final User? user = _auth.currentUser;
      return user?.uid; // Return the user's unique ID if logged in
    } catch (e) {
      // Handle any errors or exceptions
      print('Error getting user ID: $e');
      return null; // Return null if no user is logged in or an error occurs
    }
  }
  Future<void> managerSignOut() async {
    await _auth.signOut();
  }
}
