import 'package:flutter/material.dart';
import 'package:uni_hub/authentication/avatar_setup_page.dart';
import 'package:uni_hub/authentication/interests_setup_page.dart';
import 'package:uni_hub/authentication/about_setup_page.dart';
import 'package:uni_hub/authentication/login_page.dart'; // Added for back fallback
import 'package:uni_hub/pages/home/homepage.dart';

class OnboardingPage extends StatefulWidget {
  final String userId;

  const OnboardingPage({required this.userId, super.key});

  @override
  _OnboardingPageState createState() => _OnboardingPageState();
}

class _OnboardingPageState extends State<OnboardingPage> {
  static const _animationDuration = Duration(milliseconds: 300);
  static const _animationCurve = Curves.easeInOut;
  static const _dotSize = 10.0;
  static const _dotSpacing = 5.0;

  int _currentIndex = 0;
  final PageController _pageController = PageController();

  void _nextPage() {
    if (_currentIndex < 2) {
      _pageController.nextPage(
        duration: _animationDuration,
        curve: _animationCurve,
      );
    }
  }

  void _previousPage() {
    if (_currentIndex > 0) {
      _pageController.previousPage(
        duration: _animationDuration,
        curve: _animationCurve,
      );
    }
  }

  void _getStarted() {
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(builder: (context) => const Homepage()),
    );
  }

  void _skipOnboarding() {
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(builder: (context) => const Homepage()),
    );
  }

  // Handle back button press by redirecting to LoginPage
  Future<bool> _onWillPop() async {
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(builder: (context) => LoginPage()),
    );
    return false; // Prevent default back behavior
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return WillPopScope(
      onWillPop: _onWillPop, // Handle back button press
      child: Scaffold(
        body: Stack(
          children: [
            PageView(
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
                  previousPage: _previousPage,
                ),
                AboutSetupPage(
                  userId: widget.userId,
                  getStarted: _getStarted,
                  previousPage: _previousPage,
                ),
              ],
            ),
            Positioned(
              top: 40,
              right: 20,
              child: TextButton(
                onPressed: _skipOnboarding,
                child: const Text('Skip', style: TextStyle(fontSize: 16)),
              ),
            ),
          ],
        ),
        bottomNavigationBar: Padding(
          padding: const EdgeInsets.only(bottom: 20.0), // Fixed typo
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              _buildDotIndicator(),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildDotIndicator() {
    return Row(
      children: List.generate(3, (index) {
        return Container(
          margin: const EdgeInsets.symmetric(horizontal: _dotSpacing),
          width: _dotSize,
          height: _dotSize,
          decoration: BoxDecoration(
            color: _currentIndex == index
                ? Theme.of(context).colorScheme.primary
                : Colors.grey,
            shape: BoxShape.circle,
          ),
        );
      }),
    );
  }
}
