import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:fluttertoast/fluttertoast.dart';
import 'package:uni_hub/components/club.dart';
import 'package:uni_hub/components/user.dart';
import 'package:uni_hub/pages/home/profile_page.dart';

import '../home/searched_profile.dart';

class MembersListPage extends StatelessWidget {
  final String clubID;

  const MembersListPage({Key? key, required this.clubID}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    ClubsCollection clubsCollection = ClubsCollection();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Club Members'),
      ),
      body: FutureBuilder<List<ClubMember>>(
        future: clubsCollection.fetchClubMembers(clubID),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }

          if (snapshot.hasError) {
            return Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: const [
                  Icon(Icons.error, color: Colors.red, size: 60),
                  SizedBox(height: 10),
                  Text(
                    'Error fetching members.',
                    style: TextStyle(fontSize: 16),
                  ),
                ],
              ),
            );
          }

          if (!snapshot.hasData || snapshot.data!.isEmpty) {
            return Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: const [
                  Icon(Icons.group_off, color: Colors.grey, size: 60),
                  SizedBox(height: 10),
                  Text(
                    'No members found.',
                    style: TextStyle(fontSize: 16),
                  ),
                ],
              ),
            );
          }

          List<ClubMember> members = snapshot.data!;

          return ListView.builder(
            itemCount: members.length,
            itemBuilder: (context, index) {
              ClubMember member = members[index];

              return Card(
                margin: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                elevation: 2,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
                child: ListTile(
                  leading: CircleAvatar(
                    backgroundImage: AssetImage('assets/av6.png'),
                    radius: 25,
                  ),
                  title: Text(
                    member.userName,
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                  subtitle: Text(member.role),
                  trailing: Text(
                    'Joined: ${member.joinedAt.toLocal().toString().split(' ')[0]}',
                    style: const TextStyle(fontSize: 12, color: Colors.grey),
                  ),
                  onTap: () => navigateToProfile(context, member.userID),
                ),
              );
            },
          );
        },
      ),
    );
  }

  void navigateToProfile(BuildContext context, String userID) async {
    final s = await StudentUsersCollection().fetchUser(userID);
    s == null
        ? Fluttertoast.showToast(msg: 'user not found')
        : Navigator.push(
            context,
            MaterialPageRoute(
              builder: (context) =>
                  FirebaseAuth.instance.currentUser?.uid != userID
                      ? SearchedProfile(user: s!)
                      : ProfilePage(userId: userID),
            ),
          );
  }
}

class MemberProfilePage extends StatelessWidget {
  final String userID;

  const MemberProfilePage({Key? key, required this.userID}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    // Dummy profile page for demonstration
    return Scaffold(
      appBar: AppBar(
        title: const Text('Member Profile'),
      ),
      body: Center(
        child: Text('Profile of user with ID: $userID'),
      ),
    );
  }
}
