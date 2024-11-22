
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

class AboutSetupPage extends StatefulWidget {
  final String userId;
  final Function getStarted;
  final Function previousPage;

  const AboutSetupPage({Key? key,required this.userId, required this.getStarted, required this.previousPage}) : super(key: key);

  @override
  _AboutSetupPageState createState() => _AboutSetupPageState();
}

class _AboutSetupPageState extends State<AboutSetupPage> {

  Future<void> _goBack() async {
    widget.previousPage();
  }
    Future<void> _goNext() async {
    widget.getStarted();
  }

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Text("About setup", style: TextStyle(fontSize: 24)),
          const SizedBox(height: 20),
      Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          IconButton(
            icon: const Icon(Icons.arrow_back),
            onPressed: () {
              _goBack();
            },
          ),
          ElevatedButton(
            onPressed: () => _goNext(),
            child: const Text("Get Started"),
          ),
        ],
      ),
    ])
    );
  }
}