import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import '../themes/custom_scaffold.dart';

class MyClubsPage extends StatefulWidget {
  const MyClubsPage({Key? key}) : super(key: key);

  @override
  State<MyClubsPage> createState() => _MyClubsPageState();
}

class _MyClubsPageState extends State<MyClubsPage> {
  final CollectionReference clubsCollection =
      FirebaseFirestore.instance.collection('clubs');
  final String currentUserId =
      'userId'; // Replace with actual logged-in user ID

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

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return DefaultTabController(
      length: 2,
      child: CustomScaffold(
        appBar: AppBar(
          title: const Text('My Clubs'),
          bottom: TabBar(
            indicatorColor: theme.colorScheme.primary,
            labelColor: theme.colorScheme.onPrimary,
            unselectedLabelColor: theme.colorScheme.onSurface,
            tabs: const [
              Tab(text: "Memberships"),
              Tab(text: "Administration"),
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
                      subtitle: Text(club['description']),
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
                  .where('createdBy', isEqualTo: currentUserId)
                  .snapshots(),
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                }
                if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
                  return const Center(child: Text("No clubs found."));
                }
                final adminClubs = snapshot.data!.docs;
                return Column(
                  children: [
                    Expanded(
                      child: ListView.builder(
                        itemCount: adminClubs.length,
                        itemBuilder: (context, index) {
                          final club = adminClubs[index];
                          return ListTile(
                            title: Text(club['clubName']),
                            subtitle: Text(club['description']),
                            trailing: IconButton(
                              icon: const Icon(Icons.event),
                              onPressed: () {
                                // Navigate to event management
                              },
                            ),
                          );
                        },
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.all(16.0),
                      child: ElevatedButton(
                        onPressed: () {
                          // Show create club dialog
                        },
                        child: const Text('Create New Club'),
                      ),
                    ),
                  ],
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}
