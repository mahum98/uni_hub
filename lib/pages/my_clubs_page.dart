import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:fluttertoast/fluttertoast.dart';
import 'package:uni_hub/components/user.dart';
import '../themes/custom_scaffold.dart';

class MyClubsPage extends StatefulWidget {
  const MyClubsPage({Key? key}) : super(key: key);

  @override
  State<MyClubsPage> createState() => _MyClubsPageState();
}

class _MyClubsPageState extends State<MyClubsPage> {
  final CollectionReference clubsCollection =
      FirebaseFirestore.instance.collection('clubs');
  final UsersCollection usersCollection = UsersCollection(); // Create instance

  Future<void> _createClub(String clubName, String clubDescription) async {
    try {
      // Fetch current user details using UsersCollection
      final userDetails = await usersCollection.getCurrentUserDetails();

      // Create a new club document
      DocumentReference clubRef = await clubsCollection.add({
        'clubName': clubName,
        'description': clubDescription,
        'createdBy': userDetails['userId'],
        'createdByName': userDetails['username'],
        'createdAt': Timestamp.now(),
      });

      // Create a new subcollection "clubMembers" and add the current user as admin
      await clubRef.collection('clubMembers').doc(userDetails['userId']).set({
        'userId': userDetails['userId'],
        'userName': userDetails['username'],
        'role': 'admin', // Assigning the current user as admin
      });
      await clubRef.update({'memberCount': FieldValue.increment(1)});

      Fluttertoast.showToast(
          msg: 'Club Created.', toastLength: Toast.LENGTH_LONG
      );
    } catch (e) {
      Fluttertoast.showToast(
          msg: 'Error creating club.', toastLength: Toast.LENGTH_LONG
      );
    }
  }

  void _showCreateClubDialog(BuildContext context) {
    final TextEditingController nameController = TextEditingController();
    final TextEditingController descriptionController = TextEditingController();

    showDialog(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          title: const Text("Create New Club"),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: nameController,
                  decoration: const InputDecoration(
                    labelText: "Club Name",
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: descriptionController,
                  decoration: const InputDecoration(
                    labelText: "Club Description",
                    border: OutlineInputBorder(),
                  ),
                  maxLines: 3,
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.of(context).pop(); // Close the dialog
              },
              child: const Text("Cancel"),
            ),
            ElevatedButton(
              onPressed: () {
                final clubName = nameController.text.trim();
                final clubDescription = descriptionController.text.trim();

                if (clubName.isEmpty) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text("Club name is required!")),
                  );
                  return;
                }

                _createClub(clubName, clubDescription);

                Navigator.of(context).pop(); // Close the dialog
              },
              child: const Text("Create"),
            ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return DefaultTabController(
      length: 2,
      child: CustomScaffold(
        appBar: AppBar(
          title: const Text('My Clubs'),
          bottom: TabBar(
            indicator: BoxDecoration(
              borderRadius: BorderRadius.only(
                  topLeft: Radius.circular(15), topRight: Radius.circular(15)),
              color: theme.colorScheme.primary,
            ),
            labelColor: theme.colorScheme.onPrimary,
            unselectedLabelColor: theme.colorScheme.onSurface.withOpacity(0.6),
            labelStyle: theme.textTheme.bodyLarge,
            unselectedLabelStyle: theme.textTheme.bodyLarge,
            indicatorSize: TabBarIndicatorSize.tab,
            tabs: const [
              Tab(child: Text("Memberships")),
              Tab(child: Text("Administration")),
            ],
          ),
        ),
        body: TabBarView(
          children: [
            // Memberships Tab Content
            Center(
              child: Text(
                "Memberships Content Here",
                style: const TextStyle(fontSize: 18),
              ),
            ),
            // Administration Tab Content with Create New Club Button
            Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  const Text(
                    "Administration Content Here",
                    style: TextStyle(fontSize: 18),
                  ),
                  const SizedBox(height: 20),
                  ElevatedButton(
                    onPressed: () {
                      _showCreateClubDialog(context);
                    },
                    child: const Text('Create New Club'),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
