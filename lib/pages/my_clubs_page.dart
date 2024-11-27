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
  final ClubsCollection clubs = ClubsCollection();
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

    final theme = Theme.of(context);
    return DefaultTabController(
      length: 2,
      child: CustomScaffold(
        appBar: AppBar(
          title: const Text('My Clubs'),
          actions: [
            IconButton(
              icon: const Icon(Icons.add_circle_sharp),
              onPressed: () => _showCreateClubDialog(context),
            )
          ],
          bottom: TabBar(
            indicator: BoxDecoration(
              borderRadius: const BorderRadius.only(
                topLeft: Radius.circular(10),
                topRight: Radius.circular(10),
              ),
              color: theme.colorScheme.primary,
            ),
            labelColor: theme.colorScheme.onPrimary,
            unselectedLabelColor: theme.colorScheme.onSurface.withOpacity(0.6),
            labelStyle: theme.textTheme.bodyLarge,
            unselectedLabelStyle: theme.textTheme.bodyLarge,
            indicatorSize: TabBarIndicatorSize.tab,
            tabs: const [
              Tab(text: "Memberships"),
              Tab(text: "Administration"),
            ],
          ),
        ),
        body: TabBarView(
          children: [
            // Memberships Tab
            _buildClubList(
              stream: clubs.getMemberClubs(currentUserId!),
              emptyMessage: "You have not joined any clubs.",
              trailingIcon: Icons.chat,
              onTrailingPressed: (club) {
                // Navigate to club discussions
              },
            ),
            // Administration Tab
            _buildClubList(
              stream: clubs.getAdminClubs(currentUserId!),
              emptyMessage: "You do not administer any clubs.",
              trailingIcon: Icons.event,
              onTrailingPressed: (club) {
                // Navigate to event management
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildClubList({
    required Stream<List<Club>> stream,
    required String emptyMessage,
    required IconData trailingIcon,
    required Function(Map<String, dynamic>) onTrailingPressed,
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
          return Center(
            child: Text(
              emptyMessage,
              style: const TextStyle(fontSize: 16, color: Colors.grey),
            ),
          );
        }

        final clubs = snapshot.data!;
        return ListView.builder(
          itemCount: clubs.length,
          itemBuilder: (context, index) {
            final clubData = clubs[index].toFirestore();
            return ListTile(
              title: Text(clubData['clubName']),
              subtitle: Text(
                clubData['clubDescription'],
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
              trailing: IconButton(
                icon: Icon(trailingIcon),
                onPressed: () => onTrailingPressed(clubData),
              ),
            );
          },
        );
      },
    );
  }
}
