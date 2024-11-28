import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:uni_hub/clubs/club.dart';
import 'package:uni_hub/components/user.dart';
import 'package:uni_hub/events/event_creation_page.dart';
import 'package:uni_hub/events/event.dart';
import 'members_list_page.dart';

import 'package:intl/intl.dart'; // For date formatting
class ClubProfilePage extends StatefulWidget {
  final Club club;

  const ClubProfilePage({Key? key, required this.club}) : super(key: key);

  @override
  State<ClubProfilePage> createState() => _ClubProfilePageState();
}

class _ClubProfilePageState extends State<ClubProfilePage> {
  late String currentUserName;
  late int memberCount = widget.club.memberCount;
  String currentUserID = FirebaseAuth.instance.currentUser!.uid;
  bool isMember = false;
  bool isAdmin = false;
  bool isMembershipLoading = false;

  // To store the fetched events
  List<Event> clubEvents = [];
  bool isLoadingEvents = true;

  @override
  void initState() {
    super.initState();
    _initializePage();
  }

  Future<void> _initializePage() async {
    try {
      final username = await StudentUsersCollection().getUsername(currentUserID);
      final userRole = await ClubsCollection().getUserRoleInClub(widget.club.clubID, currentUserID);

      // Fetch updated member count
      final clubData = await ClubsCollection().getClubData(widget.club.clubID);

      // Fetch events for the club
      final events = await EventCollection().getEventsByClub(widget.club.clubID);

      setState(() {
        currentUserName = username;
        isMember = userRole == 'member';
        isAdmin = userRole == 'admin';
        memberCount = clubData?['memberCount'] ?? widget.club.memberCount;
        clubEvents = events;
        isLoadingEvents = false;
      });
    } catch (e) {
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
          clubID: widget.club.clubID,
        );
        setState(() {
          memberCount--;
        });
      } else {
        await ClubsCollection().addUserToClub(
          userID: currentUserID,
          clubID: widget.club.clubID,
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
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.club.clubName),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16.0),
        children: [
          // Club Name
          Center(
            child: Text(
              widget.club.clubName,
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
                widget.club.clubDescription.isNotEmpty
                    ? widget.club.clubDescription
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
                  builder: (context) =>
                      MembersListPage(clubID: widget.club.clubID),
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

          // Role-based View
          if (isAdmin)
            _buildAdminView()
          else if (isMember)
            _buildMemberView()
          else
            _buildNonMemberView(),

          const SizedBox(height: 32),

          // Club Events Section
          const Text(
            "Club Events",
            style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 16),
          isLoadingEvents
              ? const Center(child: CircularProgressIndicator())
              : clubEvents.isEmpty
              ? const Center(
            child: Text(
              "No events available.",
              style: TextStyle(fontSize: 16, color: Colors.grey),
            ),
          )
              : ListView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: clubEvents.length,
            itemBuilder: (context, index) {
              return _buildEventCard(clubEvents[index]);
            },
          ),
        ],
      ),
    );
  }


  Widget _buildEventCard(Event event) {
    // Convert Timestamp to DateTime
    DateTime eventDateTime = event.eventDate.toDate();

    // Format the date and time
    String formattedDate = DateFormat('MMMM dd, yyyy').format(eventDateTime);
    String formattedTime = DateFormat('h:mm a').format(eventDateTime);

    return Card(
      margin: const EdgeInsets.only(bottom: 16.0),
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Event Name
            Text(
              event.eventName,
              style: const TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 8),
            // Event Date and Time
            Row(
              children: [
                const Icon(Icons.calendar_today, size: 16, color: Colors.grey),
                const SizedBox(width: 8),
                Text(
                  'Date: $formattedDate',
                  style: const TextStyle(fontSize: 14, color: Colors.grey),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                const Icon(Icons.access_time, size: 16, color: Colors.grey),
                const SizedBox(width: 8),
                Text(
                  'Time: $formattedTime',
                  style: const TextStyle(fontSize: 14, color: Colors.grey),
                ),
              ],
            ),
            const SizedBox(height: 8),
            // Event Type
            Row(
              children: [
                const Icon(Icons.category, size: 16, color: Colors.grey),
                const SizedBox(width: 8),
                Text(
                  'Type: ${event.eventType}',
                  style: const TextStyle(fontSize: 14, color: Colors.grey),
                ),
              ],
            ),
            const SizedBox(height: 8),
            // Event Location
            Row(
              children: [
                const Icon(Icons.location_on, size: 16, color: Colors.grey),
                const SizedBox(width: 8),
                Text(
                  'Location: ${event.location}',
                  style: const TextStyle(fontSize: 14, color: Colors.grey),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildAdminView() {
    return Center(
      child: ElevatedButton.icon(
        onPressed: () {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (context) => EventCreationPage(clubID: widget.club.clubID),
            ),
          );
        },
        icon: const Icon(Icons.event),
        label: const Text("Add an Event"),
      ),
    );
  }

  Widget _buildMemberView() {
    return Center(
      child: ElevatedButton.icon(
        onPressed: isMembershipLoading ? null : _toggleMembership,
        style: ElevatedButton.styleFrom(
          padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 24),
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
    );
  }

  Widget _buildNonMemberView() {
    return Center(
      child: ElevatedButton.icon(
        onPressed: isMembershipLoading ? null : _toggleMembership,
        icon: isMembershipLoading
            ? const SizedBox(
          width: 18,
          height: 18,
          child: CircularProgressIndicator(
            color: Colors.white,
            strokeWidth: 2,
          ),
        )
            : const Icon(Icons.person_add),
        label: const Text(
          "Join Club",
          style: const TextStyle(fontSize: 18),
        ),
      ),
    );
  }
}
