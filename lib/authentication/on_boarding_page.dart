import 'package:flutter/material.dart';
import 'package:uni_hub/authentication/avatar_setup_page.dart';
import 'package:uni_hub/authentication/interests_setup_page.dart';
import 'package:uni_hub/authentication/about_setup_page.dart';
import 'package:uni_hub/pages/home/homepage.dart';

class OnboardingPage extends StatefulWidget {
  final String userId; // Pass userId from the signup page

  const OnboardingPage({Key? key, required this.userId}) : super(key: key);

  @override
  _OnboardingPageState createState() => _OnboardingPageState();
}

class _OnboardingPageState extends State<OnboardingPage> {
  int _currentIndex = 0;
  final PageController _pageController = PageController();

  void _nextPage() {
    if (_currentIndex < 2) {
      _pageController.nextPage(
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeInOut,
      );
    }
  }

  void _getStarted() {
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(builder: (context) => const Homepage()),
    );
  }

  void _previousPage() {
    if (_currentIndex > 0) {
      _pageController.previousPage(
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeInOut,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: PageView(
        controller: _pageController,
        onPageChanged: (index) {
          setState(() {
            _currentIndex = index;
          });
        },
        children: [
          AvatarSetupPage(userId: widget.userId, nextPage: _nextPage),
          InterestsSetupPage(
              userId: widget.userId,
              nextPage: _nextPage,
              previousPage: _previousPage),
          AboutSetupPage(
              userId: widget.userId,
              getStarted: _getStarted,
              previousPage: _previousPage),
        ],
      ),
      bottomNavigationBar: Padding(
        padding: const EdgeInsets.only(bottom: 20.0),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: List.generate(3, (index) {
            return Container(
              margin: const EdgeInsets.symmetric(horizontal: 5),
              width: 10,
              height: 10,
              decoration: BoxDecoration(
                color: _currentIndex == index
                    ? Theme.of(context).colorScheme.primary
                    : Colors.grey,
                shape: BoxShape.circle,
              ),
            );
          }),
        ),
      ),
    );
  }
}
