import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fluttertoast/fluttertoast.dart';
import 'package:uni_hub/pages/homepage.dart';
import 'package:uni_hub/authentication/fields.dart';

import '../components/user.dart';

class SignUpPage extends StatefulWidget {
  @override
  _SignUpPageState createState() => _SignUpPageState();
}

class _SignUpPageState extends State<SignUpPage> {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final TextEditingController usernameController = TextEditingController();
  final TextEditingController emailController = TextEditingController();
  final TextEditingController passwordController = TextEditingController();
  final String signinTop = "assets/login_top.png";
  final String pink_circle = "assets/pink_circle.png";
  final String bottomImage = "assets/cloud.png";
  // Function to check the domain of the email
  bool isCuiEmail(String email) {
    return email.endsWith('@cui.com');
  }

  Future<void> signUp() async {
    final email = emailController.text.trim();
    final password = passwordController.text.trim();
    final username = usernameController.text.trim();

    // Check if any field is empty
    if (username.isEmpty || email.isEmpty || password.isEmpty) {
      Fluttertoast.showToast(
          msg: 'Please fill in all fields.', toastLength: Toast.LENGTH_LONG);
      return;
    }

    // Check if the email has the allowed domain
    if (!isCuiEmail(email)) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Please use a "@cui.edu.pk" email to sign up.')),
      );
      return;
    }

    try {
      // Check if the username already exists
      bool isUsernameTaken = await UsersCollection()
          .isUsernameInUsersCollection(username: username);
      if (isUsernameTaken) {
        Fluttertoast.showToast(
          msg: 'Username already taken, please choose another one.',
          toastLength: Toast.LENGTH_LONG,
        );
        return;
      }

      // Attempt to create a new user
      UserCredential userCredential =
      await _auth.createUserWithEmailAndPassword(
        email: email,
        password: password,
      );

      // Set default profile picture
      String defaultProfilePicture = 'assets/avatar.png';

      // Save user info to Firestore with default profile picture
      String userId = userCredential.user!.uid;
      await UsersCollection().addUserInfo(
        userId: userId,
        userEmail: email,
        userName: username,
        profilePicture: defaultProfilePicture,
        userRole: 'student',
        friendCount: 0,
        department: 'not specified',
        about: 'hello there',
      );

      // Show success toast and navigate to HomePage
      Fluttertoast.showToast(msg: 'Signup successful!', toastLength: Toast.LENGTH_SHORT);
      await Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute(builder: (_) => Homepage()),
            (Route<dynamic> route) => false,
      );
    } on FirebaseAuthException catch (e) {
      String message = '';
      if (e.code == 'email-already-in-use') {
        message = 'This email is already registered';
      } else if (e.code == 'weak-password') {
        message = 'The password provided is too weak.';
      } else {
        message = 'An error occurred: ${e.message}';
      }
      Fluttertoast.showToast(msg: message, toastLength: Toast.LENGTH_LONG);
    } catch (e) {
      print('Unexpected error during sign-up: $e');
      Fluttertoast.showToast(
          msg: 'An unexpected error occurred: ${e.toString()}',
          toastLength: Toast.LENGTH_LONG);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Stack(
        children: [
          // Background Images
          Positioned(
            top: 0,
            left: 0,
            child: Opacity(
              opacity: 0.7,
              child: Image.asset(
                signinTop,
                width: 300, // Dynamic width
              ),
            ),
          ),
          Positioned(
            top: 40,
            right: 0,
            child: Opacity(
              opacity: 0.6,
              child: Image.asset(
                pink_circle,
                width: 250, // Dynamic width
              ),
            ),
          ),
          Positioned(
            bottom: 0,
            right: 0,
            child: Opacity(
              opacity: 0.4,
              child: Image.asset(
                bottomImage,
                width: 250, // Dynamic width
              ),
            ),
          ),
          LayoutBuilder(
            builder: (context, constraints) {
              return SingleChildScrollView(
                child: ConstrainedBox(
                  constraints: BoxConstraints(minHeight: constraints.maxHeight),
                  child: Padding(
                    padding: const EdgeInsets.all(20.0),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        SizedBox(
                            height:
                                constraints.maxHeight * 0.15), // Adjust height
                        Center(
                          child: Text(
                            "Create New Account",
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 24,
                            ),
                          ),
                        ),
                        SizedBox(height: 60),
                        UsernameField(usernameController: usernameController),
                        SizedBox(height: 20),
                        EmailField(emailController: emailController),
                        SizedBox(height: 20),
                        PasswordField(passwordController: passwordController),
                        SizedBox(height: 40),
                        ElevatedButton(
                          onPressed: signUp,
                          style: ElevatedButton.styleFrom(
                            backgroundColor:
                                Theme.of(context).colorScheme.primary,
                            padding: const EdgeInsets.symmetric(
                                vertical: 16.0,
                                horizontal: 24.0), // Adjust padding
                            minimumSize: Size(
                                MediaQuery.of(context).size.width * 0.8,
                                50), // Dynamic width
                          ),
                          child: Text(
                            "Create Account",
                            style: TextStyle(
                                color: Theme.of(context).colorScheme.onPrimary),
                          ),
                        ),
                        SizedBox(height: 10),
                        TextButton(
                          onPressed: () {
                            Navigator.pop(context);
                          },
                          child: Text("Already have an account? Login"),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}
