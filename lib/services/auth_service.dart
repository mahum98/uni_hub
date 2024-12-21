import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:fluttertoast/fluttertoast.dart';
import 'package:uni_hub/appManagerPages/app_manager_home.dart';
import 'package:uni_hub/pages/home/homepage.dart';
import 'package:uni_hub/components/user.dart';
import 'package:uni_hub/authentication/on_boarding_page.dart';

class AuthService {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final StudentUsersCollection _usersCollection = StudentUsersCollection();

  Future<void> signUp({
    required String email,
    required String password,
    required String username,
    required BuildContext context,
  }) async {
    try {
      // Step 1: Check if the username already exists
      bool isUsernameTaken = await _usersCollection.isUsernameInUsersCollection(
          username: username);
      if (isUsernameTaken) {
        Fluttertoast.showToast(
          msg: 'Username already taken, please choose another one.',
          toastLength: Toast.LENGTH_LONG,
        );
        return;
      }

      // Step 2: Create a new user with Firebase Authentication
      UserCredential userCredential =
          await _auth.createUserWithEmailAndPassword(
        email: email,
        password: password,
      );

      // Step 3: Set default profile picture
      String defaultProfilePicture = 'assets/profile_avatars/av1.png';
      String defaultUserRole = 'student';
      String defaultDepartment = 'not specified';
      String defaultAbout = 'hello there!';

      // Step 4: Save user info to Firestore with default profile picture
      String userId = userCredential.user!.uid;
      await _usersCollection.addUserInfo(
        userId: userId,
        userEmail: email,
        userName: username,
        department: defaultDepartment,
        profilePicture: defaultProfilePicture,
        about: defaultAbout,
        friendCount: 0,
        userRole: defaultUserRole,
        interests: [],
      );

      // Step 5: Show success toast and navigate to HomePage
      Fluttertoast.showToast(
          msg: 'Signup successful!', toastLength: Toast.LENGTH_SHORT);
      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute(
            builder: (_) => OnboardingPage(
                  userId: userId,
                )),
        (Route<dynamic> route) => false,
      );
    } on FirebaseAuthException catch (e) {
      String message = e.code == 'email-already-in-use'
          ? 'This email is already registered'
          : 'An error occurred';
      Fluttertoast.showToast(msg: message, toastLength: Toast.LENGTH_LONG);
    } catch (e) {
      Fluttertoast.showToast(
          msg: 'An unexpected error occurred', toastLength: Toast.LENGTH_LONG);
    }
  }

  // Login Method
  Future<void> login({
    required String email,
    required String password,
    required BuildContext context,
  }) async {
    if (email.isEmpty || password.isEmpty) {
      Fluttertoast.showToast(
        msg: 'Please fill in all fields.',
        toastLength: Toast.LENGTH_LONG,
        backgroundColor: Colors.black,
        textColor: Colors.white,
        fontSize: 14.0,
      );
      return;

    }
    try {
      // Firebase Authentication login
      await _auth.signInWithEmailAndPassword(
        email: email,
        password: password,
      );
      Navigator.pushReplacement(
          context, MaterialPageRoute(builder: (_) => Homepage()));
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
          msg: 'An unexpected error occurred', toastLength: Toast.LENGTH_LONG);
    }
  }

  Future<void> signOut() async {
    await _auth.signOut();
  }
}
