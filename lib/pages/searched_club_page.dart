import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:uni_hub/components/club.dart';
import 'package:uni_hub/pages/members_list_page.dart';
import 'package:firebase_auth/firebase_auth.dart';

class ClubProfilePage extends StatefulWidget {
  final String clubID; // Pass the clubID from search results

  const ClubProfilePage({Key? key, required this.clubID}) : super(key: key);

  @override
  State<ClubProfilePage> createState() => _ClubProfilePageState();
}

class _ClubProfilePageState extends State<ClubProfilePage> {
  late DocumentReference clubRef;
  Club? club; // Store the fetched club data
  bool isMember = false;
  String currentUserID = ""; // Will be set dynamically from Firebase Auth
  final ClubsCollection clubsCollection = ClubsCollection(); // Create instance

  @override
  void initState() {
    super.initState();
    clubRef = FirebaseFirestore.instance.collection('clubs').doc(widget.clubID);

    // Get current user's ID from Firebase Auth
    currentUserID = FirebaseAuth.instance.currentUser!.uid; // Get the current user ID
    _fetchClubData(widget.clubID); // Fetch club data
    _checkMembership(); // Check if the current user is a member of the club
  }

  // Fetch club data and update the state
  Future<void> _fetchClubData(String clubID) async {
    Map<String, dynamic>? clubData = await clubsCollection.getClubData(clubID);

    if (clubData != null) {
      // Map data to Club model and update state
      setState(() {
        club = Club.fromFirestore(clubData, clubID); // Assuming Club.fromFirestore properly handles the data
      });
    } else {
      print('Failed to fetch club data');
    }
  }

  // Check if the current user is a member of the club
  Future<void> _checkMembership() async {
    DocumentReference memberRef = clubRef.collection('members').doc(currentUserID);

    final memberSnapshot = await memberRef.get();
    setState(() {
      isMember = memberSnapshot.exists; // Update membership status
    });
  }

  // Toggle membership status: Join or Leave the club
  Future<void> _toggleMembership() async {
    try {
      DocumentReference memberRef = clubRef.collection('members').doc(currentUserID);

      if (isMember) {
        // Leave the club
        await memberRef.delete();
        await clubRef.update({'memberCount': FieldValue.increment(-1)});
      } else {
        // Join the club
        await memberRef.set({
          'userName': 'Current User Name', // Replace with actual username
          'role': 'member',
          'joinedAt': FieldValue.serverTimestamp(),
        });
        await clubRef.update({'memberCount': FieldValue.increment(1)});
      }

      // Update UI
      setState(() {
        isMember = !isMember;
      });
    } catch (e) {
      print('Error toggling membership: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    if (club == null) {
      // Show loading indicator while fetching data
      return Scaffold(
        appBar: AppBar(
          title: const Text('Club Profile'),
        ),
        body: const Center(
          child: CircularProgressIndicator(),
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(club!.clubName),
      ),
      body: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: 150),
            Center(
              child: Text(
                club!.clubName,
                style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
              ),
            ),
            const SizedBox(height: 38),
            Text(
              'Description: ${club!.clubDescription}',
              style: const TextStyle(fontSize: 16),
            ),
            const SizedBox(height: 16),
            TextButton(
              onPressed: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) => MembersListPage(clubID: widget.clubID),
                  ),
                );
              },
              child: Text(
                'Members: ${club!.memberCount}',
                style: const TextStyle(fontSize: 16, decoration: TextDecoration.underline),
              ),
            ),
            SizedBox(height: 16),
            Center(
              child: ElevatedButton(
                onPressed: _toggleMembership,
                style: ElevatedButton.styleFrom(
                  backgroundColor: isMember
                      ? Theme.of(context).colorScheme.surface
                      : Theme.of(context).colorScheme.primary,
                ),
                child: Text(
                  isMember ? 'Leave Club' : 'Join Club',
                  style: TextStyle(
                    color: isMember
                        ? Theme.of(context).colorScheme.onSurface
                        : Theme.of(context).colorScheme.onPrimary,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
