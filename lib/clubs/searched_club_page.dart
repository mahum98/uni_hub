import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:uni_hub/clubs/club.dart';
import 'package:uni_hub/components/user.dart';

import 'members_list_page.dart';

class ClubProfilePage extends StatefulWidget {
  final String clubID;

  const ClubProfilePage({Key? key, required this.clubID}) : super(key: key);

  @override
  State<ClubProfilePage> createState() => _ClubProfilePageState();
}

class _ClubProfilePageState extends State<ClubProfilePage> {
  Map<String, dynamic>? club; // Store the fetched club data
  late String currentUserName;
  late int memberCount;
  bool isMember = false;
  bool isLoading = true; // Tracks overall loading state
  bool isMembershipLoading = false; // Tracks join/leave button state
  String currentUserID = FirebaseAuth.instance.currentUser!.uid;

  @override
  void initState() {
    super.initState();
    _initializePage();
  }

  Future<void> _initializePage() async {
    try {
      final fetchedClub = await ClubsCollection().getClubData(widget.clubID);
      final username = await UsersCollection().getUsername(currentUserID);
      final membershipStatus =
          await ClubsCollection().checkMembership(widget.clubID, currentUserID);

      setState(() {
        club = fetchedClub;
        currentUserName = username;
        isMember = membershipStatus;
        memberCount = club?['memberCount'] ?? 0;
        isLoading = false;
      });
    } catch (e) {
      setState(() {
        isLoading = false;
      });
      _showErrorDialog("Failed to load club data. Please try again later.");
    }
  }

  Future<void> _toggleMembership() async {
    setState(() {
      isMembershipLoading = true;
    });

    try {
      if (isMember) {
        await ClubsCollection().removeUserFromClub(
          userID: currentUserID,
          clubID: widget.clubID,
        );
        setState(() {
          memberCount--;
        });
      } else {
        await ClubsCollection().addUserToClub(
          userID: currentUserID,
          clubID: widget.clubID,
          userName: currentUserName,
          role: 'member',
        );
        setState(() {
          memberCount++;
        });
      }
      setState(() {
        isMember = !isMember;
      });
    } catch (e) {
      _showErrorDialog("Failed to update membership. Please try again.");
    } finally {
      setState(() {
        isMembershipLoading = false;
      });
    }
  }

  void _showErrorDialog(String message) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text("Error"),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text("OK"),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (isLoading) {
      return Scaffold(
        appBar: AppBar(title: const Text("Club Profile")),
        body: const Center(child: CircularProgressIndicator()),
      );
    }

    if (club == null) {
      return Scaffold(
        appBar: AppBar(title: const Text("Club Profile")),
        body: const Center(
          child: Text(
            "Club data not available.",
            style: TextStyle(fontSize: 16, color: Colors.red),
          ),
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(club!['clubName']),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16.0),
        children: [
          // Club Name
          Center(
            child: Text(
              club!['clubName'],
              style: const TextStyle(
                fontSize: 28,
                fontWeight: FontWeight.bold,
              ),
              textAlign: TextAlign.center,
            ),
          ),

          const SizedBox(height: 16),

          // Club Description
          Card(
            elevation: 2,
            child: Padding(
              padding: const EdgeInsets.all(16.0),
              child: Text(
                club!["clubDescription"].isNotEmpty
                    ? club!["clubDescription"]
                    : "No description available.",
                style: const TextStyle(fontSize: 16),
              ),
            ),
          ),

          const SizedBox(height: 16),

          // Member Count Button
          TextButton.icon(
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => MembersListPage(clubID: widget.clubID),
                ),
              );
            },
            icon: const Icon(Icons.groups),
            label: Text(
              "Members: $memberCount",
              style: const TextStyle(fontSize: 16),
            ),
          ),

          const SizedBox(height: 32),

          // Join/Leave Button
          Center(
            child: ElevatedButton.icon(
              onPressed: isMembershipLoading ? null : _toggleMembership,
              style: ElevatedButton.styleFrom(
                padding: const EdgeInsets.symmetric(
                  vertical: 12,
                  horizontal: 24,
                ),
              ),
              icon: isMembershipLoading
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        color: Colors.white,
                        strokeWidth: 2,
                      ),
                    )
                  : Icon(isMember ? Icons.person_remove : Icons.person_add),
              label: Text(
                isMember ? "Leave Club" : "Join Club",
                style: const TextStyle(fontSize: 18),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
