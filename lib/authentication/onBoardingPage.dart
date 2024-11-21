import 'package:flutter/material.dart';

class OnboardingPage extends StatefulWidget {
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
    print("Get Started pressed");
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(builder: (context) => const HomePage()),
    );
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
          Page1(nextPage: _nextPage),
          Page2(nextPage: _nextPage),
          Page3(getStarted: _getStarted),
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
                color: _currentIndex == index ? Colors.blue : Colors.grey,
                shape: BoxShape.circle,
              ),
            );
          }),
        ),
      ),
      floatingActionButton: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          // "Back" button (only visible after the first page)
          Visibility(
            visible: _currentIndex > 0,
            child: Padding(
              padding: const EdgeInsets.only(left: 24.0),
              child: FloatingActionButton(
                onPressed: () {
                  if (_currentIndex > 0) {
                    _pageController.previousPage(
                      duration: const Duration(milliseconds: 300),
                      curve: Curves.easeInOut,
                    );
                  }
                },
                child: const Icon(Icons.arrow_back, color: Colors.white),
                backgroundColor: Colors.grey, // Adjust color if needed
              ),
            ),
          ),
          // "Next" or "Get Started" button
          _currentIndex < 2
              ? FloatingActionButton(
            onPressed: _nextPage,
            child: const Icon(Icons.arrow_forward, color: Colors.white),
          )
              : ElevatedButton(
            onPressed: _getStarted,
            style: ElevatedButton.styleFrom(
              padding: const EdgeInsets.only(right: 24.0),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(30),
              ),
            ),
            child: const Text("Get Started", style: TextStyle(fontSize: 16)),
          ),
        ],
      ),
      floatingActionButtonLocation: FloatingActionButtonLocation.centerFloat,
    );
  }
}

// Page 1
class Page1 extends StatefulWidget {
  final Function nextPage;

  const Page1({Key? key, required this.nextPage}) : super(key: key);

  @override
  _Page1State createState() => _Page1State();
}

class _Page1State extends State<Page1> {
  String? selectedAvatar;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Theme.of(context).colorScheme.background,
      body: Padding(
        padding: const EdgeInsets.all(12.0),
        child: Column(
          children: [
            const SizedBox(height: 110),
            const Text(
              "Set up your profile",
              style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 50),
            const Text(
              "Choose your avatar",
              style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 30),
            Expanded(
              child: GridView.builder(
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 3,
                  crossAxisSpacing: 10,
                  mainAxisSpacing: 20,
                ),
                itemCount: 6,
                itemBuilder: (context, index) {
                  final avatarPath = "assets/av${index + 1}.png";
                  return GestureDetector(
                    onTap: () {
                      setState(() {
                        selectedAvatar = avatarPath;
                      });
                    },

                        child: CircleAvatar(
                          radius: 60, // Reduce the radius of the outer CircleAvatar
                          backgroundColor: selectedAvatar == avatarPath
                              ? Theme.of(context).colorScheme.primary
                              : Colors.grey[300], // Highlight selected circle
                          child: CircleAvatar(
                            radius: 55, // Adjust the inner radius for a thinner border
                            backgroundImage: AssetImage(avatarPath),
                          ),
                        )


                  );
                },
              ),
            ),
          ],
        ),
      ),
      // floatingActionButton: FloatingActionButton(
      //   onPressed: selectedAvatar != null ? () => widget.nextPage() : null,
      //   child: const Icon(Icons.arrow_forward),
      // ),
    );
  }
}

// Page 2
class Page2 extends StatelessWidget {
  final Function nextPage;

  const Page2({Key? key, required this.nextPage}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Text("Welcome to Page 2", style: TextStyle(fontSize: 24)),
          const SizedBox(height: 20),
          ElevatedButton(
            onPressed: () => nextPage(),
            child: const Text("Next"),
          ),
        ],
      ),
    );
  }
}

// Page 3
class Page3 extends StatelessWidget {
  final Function getStarted;

  const Page3({Key? key, required this.getStarted}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Text("Welcome to Page 3", style: TextStyle(fontSize: 24)),
          const SizedBox(height: 20),
          ElevatedButton(
            onPressed: () => getStarted(),
            child: const Text("Get Started"),
          ),
        ],
      ),
    );
  }
}

// Example Homepage for Navigation
class HomePage extends StatelessWidget {
  const HomePage({Key? key}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text("Home Page")),
      body: const Center(child: Text("Welcome to HomePage!")),
    );
  }
}
