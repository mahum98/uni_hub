import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:uni_hub/authentication/login_page.dart';
import 'package:uni_hub/authentication/start_page.dart';
import 'package:uni_hub/pages/homepage.dart';

class AuthWrapper extends StatefulWidget {
  const AuthWrapper({Key? key}) : super(key: key);

  @override
  State<AuthWrapper> createState() => _AuthWrapperState();
}

class _AuthWrapperState extends State<AuthWrapper> {
  User? user;

  @override
  void initState() {
    super.initState();
    _checkUser();
  }

  // Check if a user is already signed in
  void _checkUser() {
    FirebaseAuth.instance.authStateChanges().listen((User? currentUser) {
      if (currentUser != null) {
        setState(() {
          user = currentUser;
        });
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return user == null ? LoginPage() : Homepage();
  }
}
