import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:uni_hub/components/club_member.dart';

class MembersListPage extends StatelessWidget {
  final String clubID;

  const MembersListPage({Key? key, required this.clubID}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    ClubMembersCollection clubMembersCollection = ClubMembersCollection();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Club Members'),
      ),
      body: FutureBuilder<List<ClubMember>>(
        future: clubMembersCollection.fetchClubMembers(clubID),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }

          if (snapshot.hasError) {
            return const Center(child: Text('Error fetching members.'));
          }

          if (!snapshot.hasData || snapshot.data!.isEmpty) {
            return const Center(child: Text('No members found.'));
          }

          List<ClubMember> members = snapshot.data!;

          return ListView.builder(
            itemCount: members.length,
            itemBuilder: (context, index) {
              ClubMember member = members[index];

              return ListTile(
                title: Text(member.userName),
                subtitle: Text(member.role),
                trailing: Text(
                  'Joined: ${member.joinedAt.toLocal().toString().split(' ')[0]}',
                  style: const TextStyle(fontSize: 12, color: Colors.grey),
                ),
              );
            },
          );
        },
      ),
    );
  }
}
