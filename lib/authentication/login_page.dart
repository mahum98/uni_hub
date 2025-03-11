import 'dart:async';

import 'package:flutter/material.dart';
import 'package:fluttertoast/fluttertoast.dart';
import 'package:uni_hub/authentication/fields.dart';
import 'package:uni_hub/authentication/signup_page.dart';
import 'package:uni_hub/services/auth_service.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:shared_preferences/shared_preferences.dart';

class LoginPage extends StatefulWidget {
  const LoginPage({super.key});

  @override
  _LoginPageState createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();
  final AuthService _authService = AuthService();
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final String loginTop = "assets/Top2.png";
  final String circle = "assets/circle.png";
  final String bottomImage = "assets/cloud.png";

  int _failedAttempts = 0;
  bool _isLocked = false;
  DateTime? _lockoutTime;

  @override
  void initState() {
    super.initState();
    _loadLoginAttempts();
  }

  // Load stored failed attempts and lockout status
  Future<void> _loadLoginAttempts() async {
    SharedPreferences prefs = await SharedPreferences.getInstance();
    setState(() {
      _failedAttempts = prefs.getInt('failedAttempts') ?? 0;
      _isLocked = prefs.getBool('isLocked') ?? false;
      int? lockoutTimestamp = prefs.getInt('lockoutTimestamp');
      if (lockoutTimestamp != null) {
        _lockoutTime = DateTime.fromMillisecondsSinceEpoch(lockoutTimestamp);
        // Check if 10 minutes have passed since lockout
        if (_isLocked &&
            DateTime.now().difference(_lockoutTime!) >
                const Duration(minutes: 10)) {
          _resetLockout();
        }
      }
    });
  }

  // Save failed attempts, lock status, and lockout timestamp
  Future<void> _saveLoginAttempts(int attempts, bool locked,
      {DateTime? lockoutTime}) async {
    SharedPreferences prefs = await SharedPreferences.getInstance();
    await prefs.setInt('failedAttempts', attempts);
    await prefs.setBool('isLocked', locked);
    if (lockoutTime != null) {
      await prefs.setInt(
          'lockoutTimestamp', lockoutTime.millisecondsSinceEpoch);
    } else {
      await prefs.remove('lockoutTimestamp');
    }
  }

  // Reset lockout status
  void _resetLockout() {
    setState(() {
      _failedAttempts = 0;
      _isLocked = false;
      _lockoutTime = null;
    });
    _saveLoginAttempts(0, false);
  }

  // Forgot Password
  Future<void> _forgotPassword() async {
    String email = _emailController.text.trim();
    if (email.isEmpty) {
      Fluttertoast.showToast(
        msg: "Enter your email first",
        toastLength: Toast.LENGTH_SHORT,
        backgroundColor: Colors.black,
        textColor: Colors.white,
        fontSize: 14.0,
      );
      return;
    }

    try {
      await _auth.sendPasswordResetEmail(email: email);
      Fluttertoast.showToast(
        msg: "Password reset email sent!",
        toastLength: Toast.LENGTH_SHORT,
        backgroundColor: Colors.black,
        textColor: Colors.white,
        fontSize: 14.0,
      );
      // Prompt user to retry after resetting password
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text("Check your email and retry login"),
          action: SnackBarAction(
            label: "Retry",
            onPressed: () {
              _emailController.clear();
              _passwordController.clear();
            },
          ),
        ),
      );
    } catch (e) {
      Fluttertoast.showToast(
        msg: "Failed to send reset email",
        toastLength: Toast.LENGTH_SHORT,
        backgroundColor: Colors.black,
        textColor: Colors.white,
        fontSize: 14.0,
      );
    }
  }

  // Validate password format (SEC-4)
  bool _validatePassword(String password) {
    final passwordRegex = RegExp(
        r'^(?=.*[A-Z])(?=.*[a-z])(?=.*\d)(?=.*[@$!%*?&])[A-Za-z\d@$!%*?&]{8,}$');
    return passwordRegex.hasMatch(password);
  }

  // Login Function with attempt limit
  void _login() async {
    if (_isLocked) {
      int remainingMinutes =
          10 - DateTime.now().difference(_lockoutTime!).inMinutes;
      Fluttertoast.showToast(
        msg: "Account locked. Retry in $remainingMinutes minutes.",
        toastLength: Toast.LENGTH_SHORT,
        backgroundColor: Colors.black,
        textColor: Colors.white,
        fontSize: 14.0,
      );
      return;
    }

    String email = _emailController.text.trim();
    String password = _passwordController.text.trim();

    if (!_authService.isUniEmail(email)) {
      Fluttertoast.showToast(
        msg: 'Use a "@uni.com" email to log in',
        toastLength: Toast.LENGTH_LONG,
        backgroundColor: Colors.black,
        textColor: Colors.white,
        fontSize: 14.0,
      );
      return;
    }

    // if (!_validatePassword(password)) {
    //   Fluttertoast.showToast(
    //     msg: 'Password must be atleast 6 chars with upper, lower, digit, special',
    //     toastLength: Toast.LENGTH_LONG,
    //     backgroundColor: Colors.black,
    //     textColor: Colors.white,
    //     fontSize: 14.0,
    //   );
    //   return;
    // }

    try {
      await _authService.login(
        email: email,
        password: password,
        context: context,
      )
          /*.timeout(const Duration(seconds: 2), onTimeout: () {
        throw TimeoutException("Login timed out after 2 seconds"); // perf nfr
      })*/
          ;

      // Reset failed attempts on successful login
      _resetLockout();
    } catch (e) {
      setState(() {
        _failedAttempts++;
      });

      // Save new failed attempt count
      await _saveLoginAttempts(_failedAttempts, false);

      if (_failedAttempts >= 5) {
        // Lock account for this device (SEC-5)
        setState(() {
          _isLocked = true;
          _lockoutTime = DateTime.now();
        });
        await _saveLoginAttempts(_failedAttempts, true,
            lockoutTime: _lockoutTime);

        // Notify user via email (SEC-5)
        await _authService.sendAccountLockEmail(email);

        Fluttertoast.showToast(
          msg: "Too many attempts. Account locked.",
          toastLength: Toast.LENGTH_LONG,
          backgroundColor: Colors.black,
          textColor: Colors.white,
          fontSize: 14.0,
        );
      } else {
        String attemptMessage = _failedAttempts >= 3
            ? "Warning: ${5 - _failedAttempts} attempts left!"
            : "Login failed. Check credentials.";
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(attemptMessage)),
        );
      }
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
                loginTop,
                width: 300,
              ),
            ),
          ),
          Positioned(
            top: 100,
            right: 10,
            child: Opacity(
              opacity: 0.6,
              child: Image.asset(
                circle,
                width: 300,
              ),
            ),
          ),
          Positioned(
            bottom: 0,
            right: 0,
            child: Opacity(
              opacity: 0.4,
              child: Image.asset(bottomImage),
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
                        SizedBox(height: constraints.maxHeight * 0.09),
                        const Center(
                          child: Text(
                            "Welcome Back!",
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 24,
                            ),
                          ),
                        ),
                        const SizedBox(height: 10),
                        const Center(
                          child: Text(
                            "Login to your account",
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 20,
                            ),
                          ),
                        ),
                        SizedBox(height: constraints.maxHeight * 0.07),
                        EmailField(
                          emailController: _emailController,
                          enabled: !_isLocked,
                        ),
                        const SizedBox(height: 20),
                        PasswordField(
                          passwordController: _passwordController,
                          enabled: !_isLocked,
                        ),
                        const SizedBox(height: 40),
                        ElevatedButton(
                          onPressed: _isLocked ? null : _login,
                          style: ElevatedButton.styleFrom(
                            backgroundColor:
                                Theme.of(context).colorScheme.primary,
                            padding: const EdgeInsets.symmetric(
                              vertical: 16.0,
                              horizontal: 24.0,
                            ),
                            minimumSize: Size(
                                MediaQuery.of(context).size.width * 0.8, 50),
                          ),
                          child: Text(
                            _isLocked
                                ? "Account Locked. Try again later..."
                                : "Login",
                            style: TextStyle(
                              color: Theme.of(context).colorScheme.onPrimary,
                            ),
                          ),
                        ),
                        const SizedBox(height: 10),
                        TextButton(
                          onPressed: _forgotPassword,
                          child: const Text('Forgot Password'),
                        ),
                        TextButton(
                          onPressed: () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (context) => SignUpPage(),
                              ),
                            );
                          },
                          child: const Text("Don't have an account? Sign Up"),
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
