import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

class Pinkscaffold extends StatelessWidget {
  final PreferredSizeWidget? appBar;
  final Widget? body;
  final String topImage;
  final String image;


  const Pinkscaffold({
    Key? key,
    this.appBar,
    this.body,
    this.topImage= "assets/yellow_circle.png",
    this.image = "assets/lines.png",
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
        appBar: appBar,
        body: Stack(
          children: [
            Positioned(
              top: 20,
              left: 0,
              child:  Opacity(
                opacity:
                0.5,
                child: Image.asset(
                  topImage,
                  width: 300,
                ),),
            ),
            Positioned(
                bottom: 0,
                left: 20,
                child: Opacity(
                  opacity:
                  0.5, // Set the desired opacity value (e.g., 0.2 for 20% opacity)
                  child: Image.asset(
                    image,
                    width: 500,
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
