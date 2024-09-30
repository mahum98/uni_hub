import 'package:flutter/material.dart';
import 'package:flutter/widgets.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:uni_hub/pages/homepage.dart';
import 'package:fluttertoast/fluttertoast.dart';

import '';

class AuthService {
  Future<void> login({
    required String email,
    required String password,
    required BuildContext context

}) async{
    try {
      await FirebaseAuth.instance.signInWithEmailAndPassword(
        email: email,
        password: password,
      );


      await Future.delayed(const Duration(seconds: 1));
      Navigator.pushReplacement(
          context,
          MaterialPageRoute(
              builder: (BuildContext context) => const Home()
          )
      );
    }on FirebaseAuthException catch(e){
      String message = '';
      if (e.code == 'user-not-found') {
        message = 'no user found';
      }else if(e.code == 'wrong-password'){
        message = 'Wrong password';

      }
      Fluttertoast.showToast(
        msg: message,
        toastLength:Toast.LENGTH_LONG,
        backgroundColor: Colors.black,
        textColor: Colors.white,
        fontSize: 14.0,

      );
    } catch(e){
      print("$e");
    }
  }
}