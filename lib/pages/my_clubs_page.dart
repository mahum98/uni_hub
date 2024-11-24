import 'package:flutter/material.dart';
import '../themes/custom_scaffold.dart';

class MyClubsPage extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2, // Number of tabs
      child: CustomScaffold(
        appBar: AppBar(
          title: const Text('My Clubs'),
          bottom: TabBar(
            labelColor: Theme.of(context).colorScheme.primary, // Selected tab text color
            unselectedLabelColor: Theme.of(context).colorScheme.secondary, // Unselected tab text color
            indicatorColor: Theme.of(context).colorScheme.primary, // Tab indicator color
            tabs: const [
              Tab(text: "Memberships"),
              Tab(text: "Administration"),
            ],
          ),
        ),
        body: TabBarView(
          children: [
            // Memberships Tab Content
            Center(
              child: Text(
                "Memberships Content Here",
                style: TextStyle(fontSize: 18),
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
                  const SizedBox(height: 20), // Add spacing between text and button
                  ElevatedButton(
                    onPressed: () {
                      // Add your button press logic here
                      print('Create New Club button pressed!');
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
