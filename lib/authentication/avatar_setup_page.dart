import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:fluttertoast/fluttertoast.dart';
import 'package:uni_hub/components/user.dart';

class AvatarSetupPage extends StatefulWidget {
  final String userId;
  final Function nextPage;

  const AvatarSetupPage(
      {Key? key, required this.userId, required this.nextPage})
      : super(key: key);

  @override
  _AvatarSetupPageState createState() => _AvatarSetupPageState();
}

class _AvatarSetupPageState extends State<AvatarSetupPage> {
  String? selectedAvatar;

  @override
  void initState() {
    super.initState();
    selectedAvatar =
        "assets/profile_avatars/av1.png"; // Default selected avatar
  }

  Future<void> _updateProfilePicture() async {
    if (selectedAvatar == null ||
        selectedAvatar == "assets/profile_avatars/av1.png") {
      // Show a message if no changes were made
      Fluttertoast.showToast(
        msg: "Default profile picture already selected.",
        toastLength: Toast.LENGTH_SHORT,
      );
      return;
    }

    try {
      // Update the profile picture in Firestore
      await StudentUsersCollection().updatePfp(widget.userId, selectedAvatar!);

      Fluttertoast.showToast(
        msg: "Profile picture updated successfully!",
        toastLength: Toast.LENGTH_SHORT,
      );
    } catch (e) {
      Fluttertoast.showToast(
        msg: "Error updating profile picture: $e",
        toastLength: Toast.LENGTH_LONG,
      );
    }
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
              "Set up your profile",
              style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 50),
            const Text(
              "Choose your avatar",
              style: TextStyle(fontSize: 18),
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
                  final avatarPath =
                      "assets/profile_avatars/av${index + 1}.png";
                  return GestureDetector(
                    onTap: () {
                      setState(() {
                        selectedAvatar = avatarPath;
                      });
                    },
                    child: CircleAvatar(
                      radius: 60,
                      backgroundColor: selectedAvatar == avatarPath
                          ? Theme.of(context).colorScheme.primary
                          : Colors.grey[300],
                      child: CircleAvatar(
                        radius: 59.5,
                        backgroundImage: AssetImage(avatarPath),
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
                    Navigator.pop(context); // Navigate to the previous page
                  },
                ),
                IconButton(
                  icon: const Icon(Icons.arrow_forward),
                  onPressed: () async {
                    await _updateProfilePicture(); // Ensure update happens before navigation
                    widget.nextPage();
                  },
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
