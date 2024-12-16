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
  final List<String> availableInterests = Data.availableInterests;

  List<String> selectedInterests = [];
  bool isNextEnabled = false;

  final Map<String, IconData> interestIcons = {
    'Music': Icons.music_note,
    'Sports': Icons.sports_soccer,
    'Art': Icons.brush,
    'Tech': Icons.computer,
    'Travel': Icons.flight_takeoff,
    'Food': Icons.fastfood_rounded,
    'Gaming': Icons.videogame_asset,
    'Fitness': Icons.fitness_center,
    'Literature': Icons.menu_book_rounded,
    'Photography': Icons.camera_alt
  };

  Future<void> _updateInterests() async {
    if (selectedInterests.isEmpty) {
      Fluttertoast.showToast(msg: "Please select at least one interest.");
      return;
    }
    try {
      await StudentUsersCollection().updateInterests(
        userId: widget.userId,
        interests: selectedInterests,
      );
      Fluttertoast.showToast(msg: "Interests updated successfully.");
      widget.nextPage();
    } catch (e) {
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
              "Select at least 3",
              style: TextStyle(fontSize: 18),
            ),
            const SizedBox(height: 30),
            Expanded(
              child: GridView.builder(
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 3,
                  crossAxisSpacing: 10,
                  mainAxisSpacing: 10,
                ),
                itemCount: availableInterests.length,
                itemBuilder: (context, index) {
                  final interest = availableInterests[index];
                  final isSelected = selectedInterests.contains(interest);
                  return GestureDetector(
                    onTap: () {
                      setState(() {
                        if (isSelected) {
                          selectedInterests.remove(interest);
                        } else {
                          selectedInterests.add(interest);
                        }
                        isNextEnabled = selectedInterests.length >= 3;
                      });
                    },
                    child: Card(
                      elevation: 5,
                      color: isSelected ? Theme.of(context).colorScheme.primary : Theme.of(context).colorScheme.surface,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            interestIcons[interest] ?? Icons.interests, // Fallback to generic icon
                            color: isSelected ? Colors.white : Theme.of(context).colorScheme.primary,
                            size: 36,
                          ),
                          const SizedBox(height: 8),
                          Text(
                            interest,
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: isSelected ? Colors.white : Colors.black,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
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
                  onPressed: _goBack,
                ),
                IconButton(
                  icon: const Icon(Icons.arrow_forward),
                  onPressed: isNextEnabled ? _updateInterests : null,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
