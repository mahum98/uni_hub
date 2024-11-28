import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:fluttertoast/fluttertoast.dart';
import 'package:uni_hub/clubs/club.dart';
import 'package:uni_hub/clubs/club_profile_page.dart';

class MyClubsPage extends StatefulWidget {
  const MyClubsPage({Key? key}) : super(key: key);

  @override
  State<MyClubsPage> createState() => _MyClubsPageState();
}

class _MyClubsPageState extends State<MyClubsPage> {
  final ClubsCollection clubs = ClubsCollection();
  final String? currentUserId = FirebaseAuth.instance.currentUser?.uid;

  void _showCreateClubDialog(BuildContext context) {
    final nameController = TextEditingController();
    final descriptionController = TextEditingController();

    if (currentUserId == null) {
      Fluttertoast.showToast(
        msg: 'You must be logged in to create a club!',
        toastLength: Toast.LENGTH_SHORT,
      );
      return;
    }

    showDialog(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          title: const Text("Create New Club"),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: nameController,
                decoration: const InputDecoration(labelText: "Club Name"),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: descriptionController,
                decoration:
                const InputDecoration(labelText: "Club Description"),
                maxLines: 3,
                maxLength: 200,
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text("Cancel"),
            ),
            ElevatedButton(
              onPressed: () async {
                final clubName = nameController.text.trim();
                final clubDescription = descriptionController.text.trim();

                if (clubName.isEmpty || clubDescription.isEmpty) {
                  Fluttertoast.showToast(
                    msg: 'Please fill all fields!',
                    toastLength: Toast.LENGTH_SHORT,
                  );
                  return;
                }

                try {
                  await clubs.createNewClub(
                    clubCreatorId: currentUserId!,
                    clubName: clubName,
                    clubDescription: clubDescription,
                  );
                  Fluttertoast.showToast(
                    msg: 'Club "$clubName" created successfully!',
                    toastLength: Toast.LENGTH_SHORT,
                  );
                  Navigator.of(context).pop();
                } catch (e) {
                  Fluttertoast.showToast(
                    msg: 'Error creating club. Please try again.',
                    toastLength: Toast.LENGTH_SHORT,
                  );
                }
              },
              child: const Text("Create"),
            ),
          ],
        );
      },
    );
  }

  void _navigateToClubProfile(BuildContext context, Club club) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => ClubProfilePage(club: club),
      ),
    );
  }

  void _openGroupDiscussions(BuildContext context, Club club) {
    Fluttertoast.showToast(
      msg: 'Navigate to discussions for "${club.clubName}"',
      toastLength: Toast.LENGTH_SHORT,
    );
    // Implement navigation to group discussions
  }

  @override
  Widget build(BuildContext context) {
    if (currentUserId == null) {
      return const Center(
        child: Text(
          "You must be logged in to view this page.",
          style: TextStyle(fontSize: 16, color: Colors.red),
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('My Clubs'),
        actions: [
          IconButton(
            icon: Icon(Icons.add, color: Theme.of(context).colorScheme.onPrimary, size: 30,),
            onPressed: () => _showCreateClubDialog(context),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16.0),
        children: [
          // Administrated Clubs Section
          const Text(
            "Administration",
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 8),
          _buildClubList(
            stream: clubs.getAdminClubs(currentUserId!),
            emptyMessage: "You do not administer any clubs.",
          ),
          Divider(height: 32, color: Theme.of(context).colorScheme.surface,),

          // Membership Clubs Section
          const Text(
            "Memberships",
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 8),
          _buildClubList(
            stream: clubs.getMemberClubs(currentUserId!),
            emptyMessage: "You have not joined any clubs.",
          ),
        ],
      ),
    );
  }

  Widget _buildClubList({
    required Stream<List<Club>> stream,
    required String emptyMessage,
  }) {
    return StreamBuilder<List<Club>>(
      stream: stream,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snapshot.hasError) {
          return const Center(
            child: Text(
              "Error fetching data. Please try again later.",
              style: TextStyle(fontSize: 16, color: Colors.red),
            ),
          );
        }
        if (!snapshot.hasData || snapshot.data!.isEmpty) {
          return Padding(
            padding: const EdgeInsets.symmetric(vertical: 8.0),
            child: Text(
              emptyMessage,
              style: const TextStyle(fontSize: 16, color: Colors.grey),
            ),
          );
        }

        final clubs = snapshot.data!;
        return Column(
          children: clubs.map((club) {
            return Card(
              elevation: 3,
              margin: const EdgeInsets.symmetric(vertical: 8),
              child: ListTile(
                contentPadding: const EdgeInsets.all(12),
                title: Text(
                  club.clubName,
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
                subtitle: Text(
                  club.clubDescription,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconButton(
                      icon: const Icon(Icons.chat),
                      onPressed: () => _openGroupDiscussions(context, club),
                    ),
                    IconButton(
                      icon: const Icon(Icons.info_outline),
                      onPressed: () => _navigateToClubProfile(context, club),
                    ),
                  ],
                ),
              ),
            );
          }).toList(),
        );
      },
    );
  }
}
