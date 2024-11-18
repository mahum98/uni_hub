import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

class SearchedScaffold extends StatelessWidget {
  final PreferredSizeWidget? appBar;
  final Widget? body;
  final String image;

  const SearchedScaffold({
    Key? key,
    this.appBar,
    this.body,
    this.image = "assets/yellowcloud.png",
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
        appBar: appBar,
        body: Stack(
          children: [
            // Background Images
            Positioned(
              top: 0,
              right: 0,
                child: Opacity(
                  opacity:
                  0.5, // Set the desired opacity value (e.g., 0.2 for 20% opacity)
                  child: Image.asset(
                    image,
                    width: 370,
                  ),
            )
            ),
            if (body != null)
              SafeArea(
                child: Padding(
                  padding: const EdgeInsets.all(8.0),
                  child: body,
                ),
              ),
          ],
        ));
  }
}
