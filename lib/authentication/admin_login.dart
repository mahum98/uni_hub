import 'package:flutter/material.dart';
import 'package:uni_hub/authentication/fields.dart';
import 'package:uni_hub/authentication/signup_page.dart';
import 'package:uni_hub/services/appManager_auth.dart';
import 'package:uni_hub/services/auth_service.dart';

class AdminLoginPage extends StatefulWidget {
  @override
  _AdminLoginPageState createState() => _AdminLoginPageState();
}

class _AdminLoginPageState extends State<AdminLoginPage> {
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();
  final AppManagerAuth _appManagerAuth = AppManagerAuth();
  // final String loginTop = "assets/Top2.png";
  // final String circle = "assets/circle.png";
  // final String bottomImage = "assets/cloud.png";

  void _login() async {
    await _appManagerAuth.managerLogin(
      email: _emailController.text.trim(),
      password: _passwordController.text.trim(),
      context: context,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Stack(
        children: [
          // Background Images
          // Positioned(
          //   top: 0,
          //   left: 0,
          //   child: Opacity(
          //     opacity: 0.7,
          //     child: Image.asset(
          //       loginTop,
          //       width: 300, // Dynamic width
          //     ),
          //   ),
          // ),
          // Positioned(
          //   top: 100,
          //   right: 10,
          //   child: Opacity(
          //     opacity: 0.6,
          //     child: Image.asset(
          //       circle,
          //       width: 300, // Dynamic width
          //     ),
          //   ),
          // ),
          //
          // Positioned(
          //   bottom: 0,
          //   right: 0,
          //   child: Opacity(
          //     opacity: 0.4,
          //     child: Image.asset(
          //       bottomImage,
          //       //width: MediaQuery.of(context).size.width * 0.6, // Dynamic width
          //     ),
          //   ),
          // ),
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
                            constraints.maxHeight * 0.09), // Adjust height
                        Center(
                          child: Text(
                            "Hello Admin",
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 24,
                            ),
                          ),
                        ),
                        SizedBox(height: 10),
                        Center(
                          child: Text(
                            "Login as Admin",
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 20,
                            ),
                          ),
                        ),
                        SizedBox(
                            height:
                            constraints.maxHeight * 0.07), // Adjust height
                        EmailField(emailController: _emailController),
                        SizedBox(height: 20),
                        PasswordField(passwordController: _passwordController),
                        SizedBox(height: 40),
                        ElevatedButton(
                          onPressed: _login,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Theme.of(context).colorScheme.primary,
                            padding: const EdgeInsets.symmetric(
                                vertical: 16.0,
                                horizontal: 24.0),
                            minimumSize: Size(
                                MediaQuery.of(context).size.width * 0.8,
                                50),
                          ),
                          child: Text(
                            "Login",
                            style: TextStyle(
                                color: Theme.of(context).colorScheme.onPrimary),
                          ),
                        ),
                        SizedBox(height: 10),
                        // TextButton(
                        //   onPressed: () {
                        //     Navigator.push(
                        //       context,
                        //       MaterialPageRoute(
                        //         builder: (context) => SignUpPage(),
                        //       ),
                        //     );
                        //   },
                        //   child: Text("Don't have an account? Sign Up"),
                        //)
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
