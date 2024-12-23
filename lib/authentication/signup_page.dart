import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:fluttertoast/fluttertoast.dart';
import 'package:uni_hub/authentication/on_boarding_page.dart';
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

  bool isUniEmail(String email) {
    return email.endsWith('@uni.com');
  }

  Future<void> signUp({required String selectedAvatar}) async {
    final email = emailController.text.trim();
    final password = passwordController.text.trim();
    final username = usernameController.text.trim();

    if (username.isEmpty || email.isEmpty || password.isEmpty) {
      Fluttertoast.showToast(
          msg: 'Please fill in all fields.', toastLength: Toast.LENGTH_LONG);
      return;
    }

    if (!isUniEmail(email)) {
      Fluttertoast.showToast(msg: 'Please use a "@uni.com" email to sign up.');
      return;
    }

    try {
      bool isUsernameTaken = await StudentUsersCollection()
          .isUsernameInUsersCollection(username: username);
      if (isUsernameTaken) {
        Fluttertoast.showToast(
          msg: 'Username already taken, please choose another one.',
          toastLength: Toast.LENGTH_LONG,
        );
        return;
      }

      UserCredential userCredential =
          await _auth.createUserWithEmailAndPassword(
        email: email,
        password: password,
      );

      String userId = userCredential.user!.uid;
      await StudentUsersCollection().addUserInfo(
        userId: userId,
        userEmail: email,
        userName: username,
        profilePicture: selectedAvatar,
        // userRole: 'student',
        friendCount: 0,
        department: 'not specified',
        about: 'Hello there',
        interests: [],
      );

      Fluttertoast.showToast(
          msg: 'Signup successful!', toastLength: Toast.LENGTH_SHORT);

      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute(
          builder: (_) => OnboardingPage(userId: userId),
        ),
        (route) => false,
      );
    } on FirebaseAuthException catch (e) {
      String message;
      if (e.code == 'email-already-in-use') {
        message = 'This email is already registered.';
      } else if (e.code == 'weak-password') {
        message = 'The password provided is too weak.';
      } else {
        message = 'An error occurred: ${e.message}';
      }
      Fluttertoast.showToast(msg: message, toastLength: Toast.LENGTH_LONG);
    } catch (e) {
      Fluttertoast.showToast(
          msg: 'An unexpected error occurred: $e',
          toastLength: Toast.LENGTH_LONG);
    }
  }

  @override
  Widget build(BuildContext context) {
    final _formKey = GlobalKey<FormState>();

    return Scaffold(
      body: Stack(
        children: [
          _buildBackgroundImages(),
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
                        SizedBox(height: constraints.maxHeight * 0.15),
                        const Text(
                          "Create New Account",
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 24,
                          ),
                        ),
                        const SizedBox(height: 60),
                        Form(
                          key: _formKey,
                          child: Column(
                            children: [
                              UsernameField(
                                usernameController: usernameController,
                                validator: (value) {
                                  if (value == null || value.isEmpty) {
                                    return 'Please enter a username';
                                  }
                                  return null;
                                },
                              ),
                              const SizedBox(height: 20),
                              EmailField(
                                emailController: emailController,
                                validator: (value) {
                                  if (value == null || value.isEmpty) {
                                    return 'Please enter an email';
                                  }
                                  if (!isUniEmail(value)) {
                                    return 'Please enter a valid email address';
                                  }
                                  return null;
                                },
                              ),
                              const SizedBox(height: 20),
                              PasswordField(
                                passwordController: passwordController,
                                validator: (value) {
                                  if (value == null || value.isEmpty) {
                                    return 'Please enter a password';
                                  }
                                  if (value.length < 6) {
                                    return 'Password must be at least 6 characters';
                                  }
                                  return null;
                                },
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 40),
                        ElevatedButton(
                          onPressed: () {
                            if (_formKey.currentState!.validate()) {
                              signUp(
                                  selectedAvatar:
                                      "assets/profile_avatars/av1.png");
                            }
                          },
                          style: ElevatedButton.styleFrom(
                            backgroundColor:
                                Theme.of(context).colorScheme.primary,
                            padding: const EdgeInsets.symmetric(
                                vertical: 16.0, horizontal: 24.0),
                            minimumSize: Size(
                                MediaQuery.of(context).size.width * 0.8, 50),
                          ),
                          child: Text(
                            "Create Account",
                            style: TextStyle(
                                color: Theme.of(context).colorScheme.onPrimary),
                          ),
                        ),
                        const SizedBox(height: 10),
                        TextButton(
                          onPressed: () {
                            Navigator.pop(context);
                          },
                          child: const Text("Already have an account? Login"),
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

  Widget _buildBackgroundImages() {
    return Stack(
      children: [
        Positioned(
          top: 0,
          left: 0,
          child: Opacity(
            opacity: 0.4,
            child: Image.asset(
              "assets/login_top.png",
              width: 300,
            ),
          ),
        ),
        Positioned(
          top: 40,
          right: 0,
          child: Opacity(
            opacity: 0.6,
            child: Image.asset(
              "assets/pink_circle.png",
              width: 250,
            ),
          ),
        ),
        Positioned(
          bottom: 0,
          right: 0,
          child: Opacity(
            opacity: 0.4,
            child: Image.asset(
              "assets/cloud.png",
              width: 250,
            ),
          ),
        ),
      ],
    );
  }
}
