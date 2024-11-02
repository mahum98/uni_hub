import 'package:flutter/material.dart';
import 'package:lottie/lottie.dart';
import 'package:uni_hub/authentication/fields.dart';
import 'package:uni_hub/authentication/login_page.dart';
import 'package:uni_hub/authentication/signup_page.dart';
import 'package:uni_hub/services/auth_service.dart';
import 'package:uni_hub/pages/homepage.dart';

class StartPage extends StatefulWidget {
  @override
  _StartPageState createState() => _StartPageState();
}

class _StartPageState extends State<StartPage> {

  final String loginTop = "assets/Top2.png";
  final String circle = "assets/circle.png";
  final String bottomImage = "assets/cloud.png";
  final String animation= "animations/1.json";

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
                width: 300, // Dynamic width
              ),
            ),
          ),
          Positioned(
            top: 50,
            right: 0,
            child: Opacity(
              opacity: 0.7,
              child: Image.asset(
                circle,
                width: 300, // Dynamic width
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
                            constraints.maxHeight * 0.09), // Adjust height

                        Center(
                          child: Lottie.asset(
                              //'https://lottie.host/5d3f64d6-7835-4c64-85e6-bf087cdbf12d/a9rAt2ICyG.json'
                            animation,
                            height: 300,
                            reverse: true,
                            repeat: true,
                            fit: BoxFit.cover,
                                                      )
                        ),
                        SizedBox(height: 10),
                        Center(
                          child: Text(
                            "University Hub",
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 24,
                            ),
                          ),
                        ),

                    ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Theme.of(context).colorScheme.surface, // Use the styleFrom method
                      ),
                      onPressed: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (context) => LoginPage(), // Ensure LoginPage is defined
                          ),
                        );
                      },// Provide a child widget for the button

                    child: Text(
                          "Continue",
                          style: TextStyle(
                              color: Theme.of(context).colorScheme.onPrimary),
                        ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
          Positioned(
            bottom: 0,
            right: 0,
            child: Opacity(
              opacity: 0.4,
              child: Image.asset(
                bottomImage,
                width: MediaQuery.of(context).size.width * 0.6, // Dynamic width
              ),
            ),
          ),
        ],
      ),
    );
  }
}
