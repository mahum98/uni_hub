import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:fluttertoast/fluttertoast.dart';
import 'package:uni_hub/authentication/fields.dart';
import 'package:uni_hub/authentication/on_boarding_page.dart';
import 'package:uni_hub/services/auth_service.dart';

import '../components/user.dart';

class SignUpPage extends StatefulWidget {
  @override
  _SignUpPageState createState() => _SignUpPageState();
}

class _SignUpPageState extends State<SignUpPage> {
  final FirebaseAuth auth = FirebaseAuth.instance;
  AuthService authService = AuthService();
  final TextEditingController usernameController = TextEditingController();
  final TextEditingController emailController = TextEditingController();
  final TextEditingController passwordController = TextEditingController();
  bool isLoading = false;

// this method should be in authService class for consistency with login
  Future<void> signUp({required String selectedAvatar}) async {
    final email = emailController.text.trim();
    final password = passwordController.text.trim();
    final username = usernameController.text.trim();

    if (username.isEmpty || email.isEmpty || password.isEmpty) {
      showToast('Please fill in all fields.', isError: true);
      return;
    }

    if (!authService.isUniEmail(email)) {
      showToast('Please use a valid "@uni.com" email.', isError: true);
      return;
    }

    if (!authService.validatePassword(password)) {
      Fluttertoast.showToast(
        msg: 'Password must be at least 6 chars with upper, lower, digit, special',
        toastLength: Toast.LENGTH_LONG,
        backgroundColor: Colors.black,
        textColor: Colors.white,
        fontSize: 14.0,
      );
      return;
    }

    setState(() => isLoading = true);
    try {
      bool isUsernameTaken = await StudentUsersCollection()
          .isUsernameInUsersCollection(username: username);
      if (isUsernameTaken) {
        showToast('Username already taken.', isError: true);
        return;
      }
// !Select department before making new user! here >>
      UserCredential userCredential = await auth
          .createUserWithEmailAndPassword(
        email: email,
        password: password,
      )
          .timeout(const Duration(seconds: 10), onTimeout: () {
        throw TimeoutException("Login timed out after 10 seconds"); // perf nfr
      });
      String userId = userCredential.user!.uid;
      await StudentUsersCollection().addUserInfo(
        userId: userId,
        userEmail: email,
        userName: username,
        profilePicture: selectedAvatar,
        friendCount: 0,
        department: 'not specified',
        about: 'Hello there',
        interests: [],
      );
// here ^^
      showToast('Signup successful!');
      if (mounted) {
        Navigator.of(context).pushAndRemoveUntil(
          MaterialPageRoute(builder: (_) => OnboardingPage(userId: userId)),
              (route) => false,
        );
      }
    } on FirebaseAuthException catch (e) {
      showToast(
          e.code == 'email-already-in-use'
              ? 'This email is already registered.'
              : e.code == 'weak-password'
              ? 'The password provided is too weak.'
              : 'An error occurred: ${e.message}',
          isError: true);
    } catch (e) {
      showToast('An unexpected error occurred: $e', isError: true);
    } finally {
      if (mounted) setState(() => isLoading = false);
    }
  }

  void showToast(String message, {bool isError = false}) {
    Fluttertoast.showToast(
      msg: message,
      toastLength: Toast.LENGTH_LONG,
      backgroundColor: isError ? Colors.red : Colors.green,
      textColor: Colors.white,
    );
  }

  @override
  void dispose() {
    usernameController.dispose();
    emailController.dispose();
    passwordController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final _formKey = GlobalKey<FormState>();

    return Scaffold(
      body: Stack(
        children: [
          const BackgroundStack(), // Reusable widget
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
                              fontWeight: FontWeight.bold, fontSize: 24),
                        ),
                        const SizedBox(height: 60),
                        Form(
                          key: _formKey,
                          child: Column(
                            children: [
                              UsernameField(
                                  usernameController: usernameController),
                              const SizedBox(height: 20),
                              EmailField(emailController: emailController),
                              const SizedBox(height: 20),
                              PasswordField(
                                  passwordController: passwordController),
                            ],
                          ),
                        ),
                        const SizedBox(height: 40),
                        ElevatedButton(
                          onPressed: isLoading
                              ? null
                              : () {
                            if (_formKey.currentState!.validate()) {
                              signUp(
                                  selectedAvatar:
                                  "assets/profile_avatars/av1.png");
                            }
                          },
                          style: ElevatedButton.styleFrom(
                            backgroundColor:
                            Theme
                                .of(context)
                                .colorScheme
                                .primary,
                            padding: const EdgeInsets.symmetric(
                                vertical: 16, horizontal: 24),
                            minimumSize: Size(
                                MediaQuery
                                    .of(context)
                                    .size
                                    .width * 0.8, 50),
                          ),
                          child: isLoading
                              ? const CircularProgressIndicator(
                              color: Colors.white)
                              : Text(
                            "Create Account",
                            style: TextStyle(
                                color: Theme
                                    .of(context)
                                    .colorScheme
                                    .onPrimary),
                          ),
                        ),
                        const SizedBox(height: 10),
                        TextButton(
                          onPressed: () => Navigator.pop(context),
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
}

// Reusable background widget
class BackgroundStack extends StatelessWidget {
  const BackgroundStack({super.key});

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        Positioned(
          top: 0,
          left: 0,
          child: Opacity(
              opacity: 0.4,
              child: Image.asset("assets/login_top.png", width: 300)),
        ),
        Positioned(
          top: 40,
          right: 0,
          child: Opacity(
              opacity: 0.6,
              child: Image.asset("assets/pink_circle.png", width: 250)),
        ),
        Positioned(
          bottom: 0,
          right: 0,
          child: Opacity(
              opacity: 0.4, child: Image.asset("assets/cloud.png", width: 250)),
        ),
      ],
    );
  }
}
