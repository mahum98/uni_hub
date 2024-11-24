import 'package:flutter/material.dart';

class ChatPageScaffold extends StatelessWidget {
  final PreferredSizeWidget? appBar;
  final Widget? body;
  final Widget? drawer;
  final String topImage;
  final String midImage;
  final String bottomImage;

  const ChatPageScaffold({
    Key? key,
    this.appBar,
    this.body,
    this.drawer,
    this.topImage = "assets/pink_circle.png",
    this.midImage = "assets/circle.png",
    this.bottomImage = "assets/cloud.png",
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      drawer: drawer,
      appBar: appBar,
      body: Stack(
        children: [
          // Background Images
          Positioned(
            top: 100,
            right: 20,
            child:  Opacity(
              opacity:
              0.4,
              child: Image.asset(
              topImage,
              width: 120,
            ),),
          ),
          Positioned(
            top: 450,
            left: 10,
            child:  Opacity(
              opacity:
              0.4,
              child: Image.asset(
              midImage,
              width: 150,
            ),),
          ),
          Positioned(
            bottom: 0,
            right: 0,
            child: Opacity(
              opacity:
              0.4,
              child: Image.asset(
                bottomImage,
                width: 250,
              ),
            ),
          ),
          // Main content
          if (body != null)
            SafeArea(
              child: Padding(
                padding: const EdgeInsets.all(8.0),
                child: body,
              ),
            ),
        ],
      ),
    );
  }
}
