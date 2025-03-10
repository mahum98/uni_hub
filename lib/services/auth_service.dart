import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:fluttertoast/fluttertoast.dart';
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
          msg: 'Username already taken',
          toastLength: Toast.LENGTH_LONG,
          backgroundColor: Colors.black,
          textColor: Colors.white,
          fontSize: 14.0,
        );
        return;
      }

      // Step 2: Create a new user with Firebase Authentication
      UserCredential userCredential =
          await _auth.createUserWithEmailAndPassword(
        email: email,
        password: password,
      );

      // Step 3: Set default profile picture and user info
      String defaultProfilePicture = 'assets/profile_avatars/av1.png';
      String defaultDepartment = 'not specified';
      String defaultAbout = 'hello there!';

      // Step 4: Save user info to Firestore
      String userId = userCredential.user!.uid;
      await _usersCollection.addUserInfo(
        userId: userId,
        userEmail: email,
        userName: username,
        department: defaultDepartment,
        profilePicture: defaultProfilePicture,
        about: defaultAbout,
        friendCount: 0,
        interests: [],
      );

      // Step 5: Show success toast and navigate to OnboardingPage
      Fluttertoast.showToast(
        msg: 'Signup successful!',
        toastLength: Toast.LENGTH_SHORT,
        backgroundColor: Colors.black,
        textColor: Colors.white,
        fontSize: 14.0,
      );
      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute(
          builder: (_) => OnboardingPage(userId: userId),
        ),
        (Route<dynamic> route) => false,
      );
    } on FirebaseAuthException catch (e) {
      String message = e.code == 'email-already-in-use'
          ? 'This email is already registered'
          : 'Signup failed';
      Fluttertoast.showToast(
        msg: message,
        toastLength: Toast.LENGTH_LONG,
        backgroundColor: Colors.black,
        textColor: Colors.white,
        fontSize: 14.0,
      );
    } catch (e) {
      Fluttertoast.showToast(
        msg: 'Unexpected error during signup',
        toastLength: Toast.LENGTH_LONG,
        backgroundColor: Colors.black,
        textColor: Colors.white,
        fontSize: 14.0,
      );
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
        msg: 'Please fill in all fields',
        toastLength: Toast.LENGTH_LONG,
        backgroundColor: Colors.black,
        textColor: Colors.white,
        fontSize: 14.0,
      );
      return;
    }

    try {
      final u = await _auth.signInWithEmailAndPassword(
        email: email,
        password: password,
      );
      final sus = await StudentUsersCollection().isSuspended(u.user!.uid);
      if (!sus)
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(builder: (_) => const Homepage()),
        );
      else
        Fluttertoast.showToast(
            msg: 'this account is suspended. contact support',
            toastLength: Toast.LENGTH_LONG);
    } on FirebaseAuthException catch (e) {
      String message;
      switch (e.code) {
        case 'invalid-email':
          message = 'Invalid email format';
          break;
        case 'invalid-credential':
          message = 'Incorrect email or password';
          break;
        default:
          message = 'Login failed';
      }
      Fluttertoast.showToast(
        msg: message,
        toastLength: Toast.LENGTH_LONG,
        backgroundColor: Colors.black,
        textColor: Colors.white,
        fontSize: 14.0,
      );
      rethrow; // Rethrow to handle in LoginPage for attempt counting
    } catch (e) {
      Fluttertoast.showToast(
        msg: 'Unexpected error during login',
        toastLength: Toast.LENGTH_LONG,
        backgroundColor: Colors.black,
        textColor: Colors.white,
        fontSize: 14.0,
      );
      rethrow;
    }
  }

  Future<void> signOut() async {
    await _auth.signOut();
  }

  bool isUniEmail(String email) {
    final emailRegex = RegExp(r'^[\w-\.]+@uni\.com$');
    return emailRegex.hasMatch(email);
  }


  // Validate password format (SEC-4)
  bool validatePassword(String password) {
    final passwordRegex = RegExp(
        r'^(?=.*[A-Z])(?=.*[a-z])(?=.*\d)(?=.*[@$!%*?&])[A-Za-z\d@$!%*?&]{8,}$');
    return passwordRegex.hasMatch(password);
  }


  Future<void> sendAccountLockEmail(String email) async {
    try {
      // ideally use firebase to send a custom email (requires Cloud Functions setup)
      // For now notify via password reset email as a placeholder
      await _auth.sendPasswordResetEmail(email: email);
      Fluttertoast.showToast(
        msg: 'Account lock notification sent',
        toastLength: Toast.LENGTH_SHORT,
        backgroundColor: Colors.black,
        textColor: Colors.white,
        fontSize: 14.0,
      );
    } catch (e) {
      print('Failed to send lockout email: $e'); // still lockout
    }
  }
}
