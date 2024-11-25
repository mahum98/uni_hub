import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:uni_hub/components/club.dart';
import 'package:uni_hub/components/club_member.dart';
import 'package:uni_hub/pages/members_list_page.dart';

class ClubProfilePage extends StatefulWidget {
  final String clubID; //passed clubID from search results

  const ClubProfilePage({Key? key, required this.clubID}) : super(key: key);

  @override
  State<ClubProfilePage> createState() => _ClubProfilePageState();
}

class _ClubProfilePageState extends State<ClubProfilePage> {
  late DocumentReference clubRef;
  Club? club; // Store the fetched club data
  bool isMember = false;
  String currentUserID = "";
  String currentUserName = "";
  int memberCount = 0;
  ClubMembersCollection clubMembersCollection = ClubMembersCollection();

  @override
  void initState() {
    super.initState();
    clubRef = FirebaseFirestore.instance.collection('clubs').doc(widget.clubID);

    // Get current user's ID from Firebase Auth
    currentUserID = FirebaseAuth.instance.currentUser!.uid;

    _fetchUsername(); // Fetch username from Firestore
    _fetchClubData(); // Fetch club data
    _checkMembership(); // Check membership status
  }

  Future<void> _fetchUsername() async {
    try {
      DocumentSnapshot userDoc = await FirebaseFirestore.instance
          .collection('users')
          .doc(currentUserID)
          .get();

      if (userDoc.exists) {
        setState(() {
          currentUserName =
              userDoc['username'] ?? 'Anonymous'; // Fetch the username
        });
      } else {
        print('User document not found for ID: $currentUserID');
      }
    } catch (e) {
      print('Error fetching username: $e');
    }
  }

  Future<void> _fetchClubData() async {
    try {
      ClubsCollection clubsCollection = ClubsCollection();
      Map<String, dynamic>? clubData = await clubsCollection.getClubData(
          widget.clubID); // Use the new method

      if (clubData != null) {
        setState(() {
          club = Club.fromFirestore(clubData, widget.clubID);
          memberCount = clubData['memberCount'] ?? 0; // Get the member count
        });
      } else {
        print('No data found for clubID: ${widget.clubID}');
      }
    } catch (e) {
      print('Error fetching club data: $e');
    }
  }

  Future<void> _checkMembership() async {
    DocumentReference memberRef = clubRef.collection('clubMembers').doc(
        currentUserID);

    final memberSnapshot = await memberRef.get();
    setState(() {
      isMember = memberSnapshot.exists; // Update membership status
    });
  }

  Future<void> _toggleMembership() async {
    try {
      DocumentReference memberRef = clubRef.collection('clubMembers').doc(
          currentUserID);

      if (isMember) {
        // Leave the club
        await memberRef.delete();
        await clubRef.update({'memberCount': FieldValue.increment(-1)});
      } else {
        // Join the club
        clubMembersCollection.addUserToClub(userID: currentUserID,
            clubID: widget.clubID,
            userName: currentUserName);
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
                style: const TextStyle(
                    fontSize: 24, fontWeight: FontWeight.bold),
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
                    builder: (context) =>
                        MembersListPage(clubID: widget.clubID),
                  ),
                );
              },
              child: Row(
                mainAxisSize: MainAxisSize.min,
                // Ensures the row size fits its children
                children: [
                  Icon(Icons.groups_rounded),
                  SizedBox(width: 8), // Adds space between the icon and text
                  Text(
                    'Members: $memberCount',
                    style: const TextStyle(fontSize: 16),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 16),
            Center(
              child: ElevatedButton(

                onPressed: _toggleMembership,
                style: ElevatedButton.styleFrom(
                  backgroundColor: isMember
                      ? Theme
                      .of(context)
                      .colorScheme
                      .surface
                      : Theme
                      .of(context)
                      .colorScheme
                      .primary,
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  // Ensures the row size fits its children
                  children: [
                    Icon(
                      isMember ? Icons.person_remove : Icons.person_add,
                      // Change icon based on membership status
                      color: isMember
                          ? Theme
                          .of(context)
                          .colorScheme
                          .onSurface
                          : Theme
                          .of(context)
                          .colorScheme
                          .onPrimary,
                    ),
                    SizedBox(width: 8),
                    // Adds space between the icon and text
                    Text(
                      isMember ? 'Leave Club' : 'Join Club',
                      style: TextStyle(
                        fontSize: 18,
                        color: isMember
                            ? Theme
                            .of(context)
                            .colorScheme
                            .onSurface
                            : Theme
                            .of(context)
                            .colorScheme
                            .onPrimary,
                      ),
                    ),
                  ],
                ),
              ),
            ),

          ],
        ),
      ),
    );
  }
}
