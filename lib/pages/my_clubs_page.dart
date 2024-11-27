import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:fluttertoast/fluttertoast.dart';
import 'package:uni_hub/clubs/club.dart';
import '../themes/custom_scaffold.dart';

class MyClubsPage extends StatefulWidget {
  const MyClubsPage({Key? key}) : super(key: key);

  @override
  State<MyClubsPage> createState() => _MyClubsPageState();
}

class _MyClubsPageState extends State<MyClubsPage> {
  final clubs = ClubsCollection();
  final String? currentUserId = FirebaseAuth.instance.currentUser?.uid;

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
              onPressed: () async {
                final clubName = nameController.text.trim();
                final clubDescription = descriptionController.text.trim();

                if (clubName.isEmpty || clubDescription.isEmpty) {
                  Fluttertoast.showToast(
                      msg: 'Please fill all fields!',
                      toastLength: Toast.LENGTH_SHORT);
                  return;
                }
                await clubs.createNewClub(
                    clubCreatorId: currentUserId!,
                    clubName: clubName,
                    clubDescription: clubDescription);
                Fluttertoast.showToast(
                    msg: 'Club $clubName created!',
                    toastLength: Toast.LENGTH_SHORT);
                Navigator.of(context).pop();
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
            StreamBuilder<List<Club>>(
              stream: clubs.getMemberClubs(currentUserId!),
              builder: (context, memberClubs) {
                if (memberClubs.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                }
                if (memberClubs.hasError) {
                  return const Center(
                      child: Text("Error fetching memberships."));
                }
                if (memberClubs.data == null || memberClubs.data!.isEmpty) {
                  return const Center(
                      child: Text("You have not joined any clubs."));
                }
                final userClubs = memberClubs.data!;
                return ListView.builder(
                  itemCount: userClubs.length,
                  itemBuilder: (context, index) {
                    final club = userClubs[index].toFirestore();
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
            StreamBuilder<List<Club>>(
              stream: clubs.getAdminClubs(currentUserId!),
              builder: (context, adminClubs) {
                if (adminClubs.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                }
                if (!adminClubs.hasData || adminClubs.data!.isEmpty) {
                  return const Center(child: Text("No clubs found."));
                }
                final userClubs = adminClubs.data!;
                return Expanded(
                  child: ListView.builder(
                    itemCount: userClubs.length,
                    itemBuilder: (context, index) {
                      final club = userClubs[index].toFirestore();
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
              },
            ),
          ],
        ),
      ),
    );
  }
}
