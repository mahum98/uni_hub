import 'package:flutter/material.dart';
import 'package:fluttertoast/fluttertoast.dart';

import '../components/user.dart';

class InterestsSetupPage extends StatefulWidget {
  final String userId;
  final Function nextPage;
  final Function previousPage;

  const InterestsSetupPage(
      {Key? key, required this.userId, required this.nextPage, required this.previousPage})
      : super(key: key);

  @override
  _InterestsSetupPageState createState() => _InterestsSetupPageState();
}

class _InterestsSetupPageState extends State<InterestsSetupPage> {
  List<String> availableInterests = [
    'Sports',
    'Music',
    'Photography',
    'Tech',
    'Art',
    'Gaming',
    'Travel',
    'Food'
        'Reading'
  ];
  List<String> selectedInterests = [];
  bool isNextEnabled = false;

  Future<void> _updateInterests() async {
    if (selectedInterests.isEmpty) {
      print("No interests selected.");
      Fluttertoast.showToast(msg: "Please select at least one interest.");
      return;
    }
    try {
      await UsersCollection().updateInterests(
        userId: widget.userId,
        interests: selectedInterests,
      );
      print("Firestore update successful for ${widget.userId}");
      Fluttertoast.showToast(msg: "Interests updated successfully.");
      widget.nextPage();
    } catch (e) {
      print("Firestore update failed: $e");
      Fluttertoast.showToast(msg: "Error updating interests: $e");
    }
  }
  Future<void> _goBack() async {
    widget.previousPage();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
        body: Padding(
        padding: const EdgeInsets.all(12.0),
          child: Column(
            children: [
              const SizedBox(height: 110),
              const Text(
                "Add your Interests",
                style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 50),
              const Text(
                "Select atleast 3",
                style: TextStyle(fontSize: 18),
              ),
              const SizedBox(height: 30),
              Expanded(
                child: GridView.builder(
                  gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 3, // 2 items per row
                    crossAxisSpacing: 10,
                    mainAxisSpacing: 10,
                  ),
                  itemCount: availableInterests.length,
                  itemBuilder: (context, index) {
                    String interest = availableInterests[index];
                    return GestureDetector(
                      onTap: () {
                        setState(() {
                          if (selectedInterests.contains(interest)) {
                            selectedInterests.remove(interest);
                          } else {
                            selectedInterests.add(interest);
                          }
                          isNextEnabled = selectedInterests.length >= 3;
                        });
                      },
                      child: Card(
                        color: selectedInterests.contains(interest)
                            ? Theme.of(context).colorScheme.primary
                            : Colors.grey[300],
                        child: Center(
                          child: Text(
                            interest,
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: selectedInterests.contains(interest)
                                  ? Colors.white
                                  : Colors.black,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
              Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                IconButton(
                  icon: const Icon(Icons.arrow_back),
                  onPressed: () {
                    _goBack();
                  },
                ),
                IconButton(
                  icon: const Icon(Icons.arrow_forward),
                  onPressed: isNextEnabled
                      ? () {
                          _updateInterests();
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content:
                                  Text("Interests saved: $selectedInterests"),
                            ),
                          );
                        }
                      : null, // Button is disabled if condition is not met
                ),
              ],
            ),
          ],
        ),
      )
    );
  }
}
