import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:fluttertoast/fluttertoast.dart';
import '../themes/custom_scaffold.dart';

class MyClubsPage extends StatefulWidget {
  const MyClubsPage({Key? key}) : super(key: key);

  @override
  State<MyClubsPage> createState() => _MyClubsPageState();
}

class _MyClubsPageState extends State<MyClubsPage> {
  final CollectionReference clubsCollection =
      FirebaseFirestore.instance.collection('clubs');
  final String? currentUserId = FirebaseAuth.instance.currentUser?.uid;
  final String? currentUserName = FirebaseAuth.instance.currentUser?.displayName;

  Future<List<QueryDocumentSnapshot>> _fetchUserClubs() async {
    final List<QueryDocumentSnapshot> userClubs = [];
    final clubs = await clubsCollection.get();

    for (var club in clubs.docs) {
      final members = await club.reference
          .collection('clubMembers')
          .doc(currentUserId)
          .get();

      if (members.exists) {
        userClubs.add(club);
      }
    }
    return userClubs;
  }

  void _showCreateClubDialog(BuildContext context) {
    final nameController = TextEditingController();
    final descriptionController = TextEditingController();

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
              onPressed: () {
                Navigator.of(context).pop();
              },
              child: const Text("Cancel"),
            ),
            ElevatedButton(
              onPressed: () {
                final clubName = nameController.text.trim();
                final clubDescription = descriptionController.text.trim();

                if (clubName.isEmpty || clubDescription.isEmpty) {
                  Fluttertoast.showToast(
                      msg: 'Please fill all fields!',
                      toastLength: Toast.LENGTH_SHORT);
                  return;
                }
                _createClub(clubName, clubDescription);
                Navigator.of(context).pop();
              },
              child: const Text("Create"),
            ),
          ],
        );
      },
    );
  }

  Future<void> _createClub(String clubName, String clubDescription) async {
    try {
      // Create a new club document
      DocumentReference clubRef = await clubsCollection.add({
        'clubName': clubName,
        'clubDescription': clubDescription,
        'clubCreatorId': currentUserId,
        'createdAt': Timestamp.now(),
      });

      // Add the creator as admin
      await clubRef.collection('clubMembers').doc(currentUserId).set({

        'userId': currentUserId,
        'userName': currentUserName,
        'role': 'admin',
        'joinedAt': Timestamp.now()
      });

      Fluttertoast.showToast(
          msg: 'Club Created.', toastLength: Toast.LENGTH_LONG);
    } catch (e) {
      Fluttertoast.showToast(
          msg: 'Error creating club.', toastLength: Toast.LENGTH_LONG);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return DefaultTabController(
      length: 2,
      child: CustomScaffold(
        appBar: AppBar(
          title: const Text('My Clubs'),
          actions: [
            IconButton(
              icon: const Icon(Icons.add_circle_sharp),
              onPressed: () {
                _showCreateClubDialog(context);
              },
            )
          ],
          bottom: TabBar(
            indicator: BoxDecoration(
              borderRadius: BorderRadius.only(
                  topLeft: Radius.circular(10), topRight: Radius.circular(10)),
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
            // Memberships Tab
            FutureBuilder<List<QueryDocumentSnapshot>>(
              future: _fetchUserClubs(),
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                }
                if (snapshot.hasError) {
                  return const Center(
                      child: Text("Error fetching memberships."));
                }
                if (snapshot.data == null || snapshot.data!.isEmpty) {
                  return const Center(
                      child: Text("You have not joined any clubs."));
                }
                final userClubs = snapshot.data!;
                return ListView.builder(
                  itemCount: userClubs.length,
                  itemBuilder: (context, index) {
                    final club = userClubs[index];
                    return ListTile(
                      title: Text(club['clubName']),
                      subtitle: Text(
                        club['clubDescription'],
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                      trailing: IconButton(
                        icon: const Icon(Icons.chat),
                        onPressed: () {
                          // Navigate to club discussions
                        },
                      ),
                    );
                  },
                );
              },
            ),
            // Administration Tab
            StreamBuilder<QuerySnapshot>(
              stream: clubsCollection
                  .where('clubCreatorId', isEqualTo: currentUserId)
                  .snapshots(),
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                }
                if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
                  return const Center(child: Text("No clubs found."));
                }
                final adminClubs = snapshot.data!.docs;
                return Expanded(
                  child: ListView.builder(
                    itemCount: adminClubs.length,
                    itemBuilder: (context, index) {
                      final club = adminClubs[index];
                      return ListTile(
                        title: Text(club['clubName']),
                        subtitle: Text(
                          club['clubDescription'],
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                        trailing: IconButton(
                          icon: const Icon(Icons.event),
                          onPressed: () {
                            // Navigate to event management
                          },
                        ),
                      );
                    },
                  ),
                );
                // Padding(
                //   padding: const EdgeInsets.all(16.0),
                //   child: ElevatedButton(
                //     onPressed: () {
                //       _showCreateClubDialog(context);
                //     },
                //     child: const Text('Create New Club'),
                //   ),
                // ),
              },
            ),
          ],
        ),
      ),
    );
  }
}
