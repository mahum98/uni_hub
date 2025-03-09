import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:fluttertoast/fluttertoast.dart';
import 'package:uni_hub/components/club.dart';
import 'package:uni_hub/components/announcement.dart';
import 'package:uni_hub/components/user.dart';
import 'package:uni_hub/pages/events/event_creation_page.dart';
import 'package:uni_hub/components/event.dart';
import 'package:uni_hub/pages/events/event_page.dart';
import 'package:uni_hub/components/join_request.dart';
import '../events/event_management_page.dart';
import 'club_management_page.dart';
import 'members_list_page.dart';
import 'package:intl/intl.dart'; // For date formatting

class ClubProfilePage extends StatefulWidget {
  final Club club;

  const ClubProfilePage({Key? key, required this.club}) : super(key: key);

  @override
  State<ClubProfilePage> createState() => _ClubProfilePageState();
}

class _ClubProfilePageState extends State<ClubProfilePage> {
  bool hasNewAnnouncements = false;

  late String currentUserName;
  late int memberCount = widget.club.memberCount;
  String currentUserID = FirebaseAuth.instance.currentUser!.uid;
  bool requested = false;
  bool isMember = false;
  bool isAdmin = false;
  bool isMembershipLoading = false;

  List<Event> clubEvents = [];
  List<Event> pastEvents = [];
  List<Announcement> announcements = [];
  bool isLoadingEvents = true;

  @override
  void initState() {
    super.initState();
    _initializePage();
    _listenForNewAnnouncements();
  }

  void _listenForNewAnnouncements() {
    FirebaseFirestore.instance
        .collection('clubs')
        .doc(widget.club.clubID)
        .collection('announcements')
        .snapshots()
        .listen((snapshot) {
      if (snapshot.docs.isNotEmpty) {
        // Check if there's a new announcement based on timestamp or some logic
        setState(() {
          hasNewAnnouncements = true;
        });
      }
    });
  }

  void _loadClubEvents() async {
    setState(() {
      isLoadingEvents = true;
    });
    try {
      final events =
          await EventCollection().getEventsByClub(widget.club.clubID);
      final now = DateTime.now();
      setState(() {
        clubEvents =
            events.where((e) => e.eventDate.toDate().isAfter(now)).toList();
        pastEvents =
            events.where((e) => e.eventDate.toDate().isBefore(now)).toList();
      });
    } catch (e) {
      Fluttertoast.showToast(msg: "Error loading events. $e");
    } finally {
      setState(() {
        isLoadingEvents = false;
      });
    }
  }

  Future<void> _initializePage() async {
    try {
      final username =
          await StudentUsersCollection().getUsername(currentUserID);
      final userRole = await ClubsCollection()
          .getUserRoleInClub(widget.club.clubID, currentUserID);
      final clubData = await ClubsCollection().getClubData(widget.club.clubID);
      final requests = await FirebaseFirestore.instance
          .collection('joinRequests')
          .where('userId', isEqualTo: currentUserID)
          .where('clubId', isEqualTo: widget.club.clubID)
          .get();
      _loadClubEvents();
      setState(() {
        currentUserName = username;
        requested = requests.docs.isNotEmpty;
        isMember = userRole == 'member';
        isAdmin = userRole == 'admin';
        memberCount = clubData?['memberCount'] ?? widget.club.memberCount;
        isLoadingEvents = false;
      });
    } catch (e) {
      _showErrorDialog("Failed to load club data. Please try again later.");
    }
  }

  List<Event> _filterEvents(List<Event> events) {
    return events.where((event) {
      if (event.isPublic) return true;
      return isMember || isAdmin;
    }).toList();
  }

  Future<void> _toggleMembership() async {
    setState(() {
      isMembershipLoading = true;
    });

    try {
      if (widget.club.status == "closed") {
        Fluttertoast.showToast(msg: "This club is not accepting new members");
        setState(() {
          isMembershipLoading = false;
        });
        return;
      }

      if (isMember) {
        await _confirmLeaveClub();
      } else if (requested) {
        await _cancelJoinRequest();
      } else if (widget.club.isPublic) {
        await _addUserToClub();
      } else {
        await _sendJoinRequest();
      }
    } catch (e) {
      print('Error in toggleMembership: $e');
      _showErrorDialog("Failed to update membership. Please try again.");
    } finally {
      if (mounted) {
        setState(() {
          isMembershipLoading = false;
        });
      }
    }
  }

  Future<void> _confirmLeaveClub() async {
    final confirmLeave = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Confirm'),
        content: const Text('Are you sure you want to leave the club?'),
        actions: [
          ElevatedButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('No'),
          ),
          OutlinedButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Yes'),
          ),
        ],
      ),
    );

    if (confirmLeave == true) {
      try {
        final success = await ClubsCollection().removeUserFromClub(
          userID: currentUserID,
          clubID: widget.club.clubID,
        );

        if (success) {
          setState(() {
            memberCount--;
            isMember = false;
          });
          Fluttertoast.showToast(msg: 'You have left the club');
        }
      } catch (e) {
        print(e);
        _showErrorDialog("Failed to leave the club. Please try again.");
      }
    }
  }

  Future<void> _cancelJoinRequest() async {
    try {
      final success = await JoinRequest().undoRequest(
        widget.club.clubID,
        currentUserID,
      );

      if (success) {
        setState(() {
          requested = false;
        });
        Fluttertoast.showToast(msg: 'Join request cancelled');
      }
    } catch (e) {
      print('Error cancelling join request: $e');
      _showErrorDialog("Failed to cancel join request. Please try again.");
    }
  }

  Future<void> _addUserToClub() async {
    try {
      await ClubsCollection().addUserToClub(
        userID: currentUserID,
        clubID: widget.club.clubID,
        userName: currentUserName,
        role: 'member',
      );

      setState(() {
        isMember = true;
        memberCount++;
      });

      Fluttertoast.showToast(msg: 'Welcome to the club!');
    } catch (e) {
      print('Error adding user to club: $e');
      _showErrorDialog("Failed to join the club. Please try again.");
    }
  }

  Future<void> _sendJoinRequest() async {
    try {
      final success = await JoinRequest().createJoinRequest(
        widget.club.clubID,
        currentUserID,
      );

      if (success) {
        setState(() {
          requested = true;
        });
        Fluttertoast.showToast(msg: 'Join request sent! Awaiting approval.');
      }
    } catch (e) {
      print('Error sending join request: $e');
      _showErrorDialog("Failed to send join request. Please try again.");
    }
  }

  void _showErrorDialog(String message) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Error'),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('OK'),
          ),
        ],
      ),
    );
  }

  void _showAnnouncementsDialog() {
    setState(() {
      hasNewAnnouncements = false; // Clear the alert when dialog is opened
    });

    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text("Announcements"),
          content: SizedBox(
            height: 400,
            child: FutureBuilder<List<Map<String, dynamic>>>(
              future: _loadAnnouncements(),
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const CircularProgressIndicator();
                } else if (snapshot.hasError) {
                  return const Text("Failed to load announcements.");
                } else if (!snapshot.hasData || snapshot.data!.isEmpty) {
                  return const Text("No announcements available.");
                }

                final announcements = snapshot.data!;
                return SizedBox(
                  width: double.maxFinite,
                  child: ListView.builder(
                    shrinkWrap: true,
                    itemCount: announcements.length,
                    itemBuilder: (context, index) {
                      final rawTimestamp = announcements[index]['timestamp'];
                      final DateTime dateTime = rawTimestamp.toDate();
                      final String formattedTime =
                          DateFormat('MMM d, h:mm a').format(dateTime);

                      return Card(
                        margin: const EdgeInsets.symmetric(vertical: 8),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16)),
                        elevation: 2,
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                announcements[index]['title'],
                                style: Theme.of(context).textTheme.bodyLarge,
                              ),
                              const SizedBox(height: 4),
                              Text(
                                announcements[index]['content'],
                                style: Theme.of(context).textTheme.bodyMedium,
                              ),
                              const SizedBox(height: 8),
                              Align(
                                alignment: Alignment.bottomRight,
                                child: Text(
                                  formattedTime,
                                  style: Theme.of(context).textTheme.bodySmall,
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                );
              },
            ),
          ),
        );
      },
    );
  }
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      floatingActionButton: (isAdmin || isMember) ? Padding(
        padding: const EdgeInsets.only(top: 16.0, right: 8.0),
        child: Stack(
          children: [
            FloatingActionButton(
              onPressed: _showAnnouncementsDialog,
              elevation: 4,
              backgroundColor: Theme.of(context).colorScheme.primaryContainer,
              foregroundColor:  Theme.of(context).colorScheme.onPrimaryContainer,
              child: const Icon(Icons.campaign),
            ),
            if (hasNewAnnouncements)
              Positioned(
                right: 0,
                top: 0,
                child: Container(
                  width: 12,
                  height: 12,
                  decoration: BoxDecoration(
                    color: Colors.red,
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: Colors.white,
                      width: 1.5,
                    ),
                  ),
                ),
              ),
          ],
        ),
      ) : null,
      floatingActionButtonLocation: FloatingActionButtonLocation.endTop,
      body: CustomScrollView(
        physics: const BouncingScrollPhysics(),
        slivers: [
          SliverAppBar(
            expandedHeight: 220.0,
            flexibleSpace: FlexibleSpaceBar(
              title: Text(
                widget.club.clubName,
                style: TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                  shadows: [
                    Shadow(
                      offset: Offset(0, 1),
                      blurRadius: 3.0,
                      color: Colors.black.withOpacity(0.7),
                    ),
                  ],
                ),
              ),
              titlePadding: const EdgeInsets.only(left: 16, bottom: 16),
              background: Stack(
                fit: StackFit.expand,
                children: [
                  widget.club.clubImageUrl.isNotEmpty
                      ? Image.network(
                    widget.club.clubImageUrl,
                    fit: BoxFit.cover,
                    errorBuilder: (context, error, stackTrace) {
                      return Center(
                        child: Icon(
                          Icons.broken_image,
                          size: 50,
                          color: Colors.grey,
                        ),
                      );
                    },
                  )
                      : Image.asset(
                    'assets/defclubimg.png',
                    fit: BoxFit.cover,
                  ),
                  // Gradient overlay for better text readability
                  Positioned.fill(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            Colors.transparent,
                            Colors.black.withOpacity(0.7),
                          ],
                          stops: const [0.6, 1.0],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            pinned: true,
            elevation: 8,
          ),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16.0, 8.0, 16.0, 16.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Club Description Card
                  Card(
                    elevation: 2,
                    margin: const EdgeInsets.only(top: 8, bottom: 16),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(16.0),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            "About",
                            style:  Theme.of(context).textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.bold,
                              color:  Theme.of(context).colorScheme.primary,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            widget.club.clubDescription.isNotEmpty
                                ? widget.club.clubDescription
                                : "No description available.",
                            style:  Theme.of(context).textTheme.bodyLarge,
                          ),
                        ],
                      ),
                    ),
                  ),

                  // Members Button and Admin/Member Controls
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(vertical: 12),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                            side: BorderSide(color: Theme.of(context).colorScheme.primary),
                          ),
                          onPressed: () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (context) => MembersListPage(clubID: widget.club.clubID),
                              ),
                            );
                          },
                          icon: Icon(Icons.groups, color:  Theme.of(context).colorScheme.primary),
                          label: Text(
                            "$memberCount members",
                            style: TextStyle(color:  Theme.of(context).colorScheme.primary),
                          ),
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(height: 16),

                  // Admin/Member/Non-Member View
                  Container(
                    alignment: Alignment.center,
                    child: (isAdmin)
                        ? _buildAdminView()
                        : (isMember)
                        ? _buildMemberView()
                        : _buildNonMemberView(),
                  ),

                  // Announcements Section
                  _buildAnnouncementsSection(),

                  // Upcoming Events Section
                  _buildEventsSection("Upcoming Events", clubEvents, isLoadingEvents),

                  // Past Events Section
                  _buildEventsSection("Past Events", pastEvents, false),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAdminView() {
    return Card(
      margin: const EdgeInsets.symmetric(vertical: 8),
      elevation: 1,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: Padding(
        padding: const EdgeInsets.all(12.0),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          children: [
            _buildAdminButton(
              icon: Icons.manage_accounts,
              label: "Manage",
              onPressed: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) => ClubManagementPage(clubID: widget.club.clubID),
                  ),
                );
              },
            ),
            _buildAdminButton(
              icon: Icons.event_available,
              label: "Events",
              onPressed: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) => EventManagementPage(clubID: widget.club.clubID),
                  ),
                );
              },
            ),
            _buildAdminButton(
              icon: Icons.add_circle_outline,
              label: "New Event",
              onPressed: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) => EventCreationPage(clubID: widget.club.clubID),
                  ),
                ).then((value) {
                  if (value == true) {
                    _loadClubEvents();
                  }
                });
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildAdminButton({
    required IconData icon,
    required String label,
    required VoidCallback onPressed,
  }) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        IconButton(
          onPressed: onPressed,
          icon: Icon(icon),
          style: IconButton.styleFrom(
            backgroundColor: Theme.of(context).colorScheme.primaryContainer,
            foregroundColor: Theme.of(context).colorScheme.onPrimaryContainer,
            padding: const EdgeInsets.all(12),
          ),
        ),
        const SizedBox(height: 4),
        Text(
          label,
          style: TextStyle(fontSize: 12),
        ),
      ],
    );
  }

  Widget _buildMemberView() {
    return ElevatedButton.icon(
      onPressed: isMembershipLoading ? null : _toggleMembership,
      style: ElevatedButton.styleFrom(
        backgroundColor: Colors.redAccent,
        foregroundColor: Colors.white,
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 24),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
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
          : const Icon(Icons.person_remove),
      label: const Text(
        "Leave Club",
        style: TextStyle(fontSize: 16),
      ),
    );
  }

  Widget _buildNonMemberView() {
    return ElevatedButton.icon(
      onPressed: isMembershipLoading ? null : _toggleMembership,
      style: ElevatedButton.styleFrom(
        backgroundColor: !requested ? Theme.of(context).colorScheme.primary : Colors.redAccent,
        foregroundColor: Colors.white,
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 24),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
        ),
        elevation: 2,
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
          : Icon(!requested ? Icons.person_add : Icons.person_remove),
      label: Text(
        !requested
            ? "Join Club"
            : widget.club.isPublic
            ? "Leave Club"
            : "Cancel Request",
        style: const TextStyle(fontSize: 16),
      ),
    );
  }

  Widget _buildAnnouncementsSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 24),
        _buildSectionHeader("Club Announcements", null),
        const SizedBox(height: 8),
        FutureBuilder<List<Map<String, dynamic>>>(
          future: _loadAnnouncements(),
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const Center(
                child: Padding(
                  padding: EdgeInsets.all(16.0),
                  child: CircularProgressIndicator(),
                ),
              );
            } else if (snapshot.hasError) {
              return Center(
                child: Padding(
                  padding: const EdgeInsets.all(16.0),
                  child: Column(
                    children: [
                      Icon(Icons.error_outline, color: Colors.red, size: 48),
                      const SizedBox(height: 8),
                      Text("Failed to load announcements."),
                    ],
                  ),
                ),
              );
            } else if (!snapshot.hasData || snapshot.data!.isEmpty) {
              return Center(
                child: Padding(
                  padding: const EdgeInsets.all(16.0),
                  child: Column(
                    children: [
                      Icon(Icons.campaign_outlined, color: Colors.grey, size: 48),
                      const SizedBox(height: 8),
                      Text("No announcements available."),
                    ],
                  ),
                ),
              );
            }

            final announcements = snapshot.data!;
            return ListView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: announcements.length,
              itemBuilder: (context, index) {
                final rawTimestamp = announcements[index]['timestamp'];
                final DateTime dateTime = rawTimestamp.toDate();
                final String formattedTime = DateFormat('MMM d, h:mm a').format(dateTime);

                return Card(
                  margin: const EdgeInsets.symmetric(vertical: 8),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  elevation: 2,
                  child: Padding(
                    padding: const EdgeInsets.all(16.0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Icon(Icons.announcement,
                                color: Theme.of(context).colorScheme.primary,
                                size: 20),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                announcements[index]['title'],
                                style: TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 16,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Text(
                          announcements[index]['content'],
                          style: TextStyle(fontSize: 14),
                        ),
                        const SizedBox(height: 8),
                        Align(
                          alignment: Alignment.bottomRight,
                          child: Text(
                            formattedTime,
                            style: TextStyle(
                              color: Colors.grey,
                              fontSize: 12,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            );
          },
        ),
      ],
    );
  }

  Widget _buildEventsSection(String title, List<Event> events, bool isLoading) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 24),
        _buildSectionHeader(
            title,
            title == "Upcoming Events" ?
            IconButton(
              onPressed: _loadClubEvents,
              icon: Icon(Icons.refresh, size: 20),
              tooltip: 'Reload Events',
            ) : null
        ),
        const SizedBox(height: 8),
        if (isLoading)
          const Center(
            child: Padding(
              padding: EdgeInsets.all(24.0),
              child: CircularProgressIndicator(),
            ),
          )
        else if (events.isEmpty)
          Center(
            child: Padding(
              padding: const EdgeInsets.all(24.0),
              child: Column(
                children: [
                  Icon(Icons.event_busy, color: Colors.grey, size: 48),
                  const SizedBox(height: 8),
                  Text("No ${title.toLowerCase()} available."),
                ],
              ),
            ),
          )
        else
          ListView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: events.length,
            itemBuilder: (context, index) {
              if (!isMember && !isAdmin && !events[index].isPublic) {
                return SizedBox.shrink();
              } else {
                return _buildEventCard(events[index]);
              }
            },
          ),
      ],
    );
  }

  Widget _buildSectionHeader(String title, Widget? trailing) {
    return Row(
      children: [
        Expanded(
          child: Text(
            title,
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.bold,
              color: Theme.of(context).colorScheme.primary,
            ),
          ),
        ),
        if (trailing != null) trailing,
      ],
    );
  }

  Widget _buildEventCard(Event event) {
    DateTime eventDateTime = event.eventDate.toDate();
    String formattedDate = DateFormat('MMMM dd, yyyy').format(eventDateTime);
    String formattedTime = DateFormat('h:mm a').format(eventDateTime);

    final bool isPastEvent = eventDateTime.isBefore(DateTime.now());

    return Card(
      margin: const EdgeInsets.symmetric(vertical: 8.0),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
      ),
      elevation: 2,
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (context) => EventPage(event: event, isAdmin: isAdmin),
            ),
          );
        },
        child: Padding(
          padding: const EdgeInsets.all(16.0),
          child: Row(
            children: [
              Container(
                width: 50,
                height: 50,
                decoration: BoxDecoration(
                  color: isPastEvent
                      ? Colors.grey.withOpacity(0.2)
                      : Theme.of(context).colorScheme.primaryContainer,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  Icons.event,
                  color: isPastEvent
                      ? Colors.grey
                      : Theme.of(context).colorScheme.primary,
                  size: 28,
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      event.eventName,
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 16,
                        color: isPastEvent ? Colors.grey[700] : null,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(
                            color: event.isPublic
                                ? Colors.green.withOpacity(0.2)
                                : Colors.orange.withOpacity(0.2),
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: Text(
                            event.isPublic ? 'Public' : 'Private',
                            style: TextStyle(
                              fontSize: 12,
                              color: event.isPublic ? Colors.green[700] : Colors.orange[700],
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            "$formattedDate at $formattedTime",
                            style: TextStyle(
                              fontSize: 13,
                              color: Colors.grey[600],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              Icon(
                Icons.arrow_forward_ios,
                size: 16,
                color: Colors.grey,
              ),
            ],
          ),
        ),
      ),
    );
  }

// // Convert Timestamp to DateTime
//     DateTime eventDateTime = event.eventDate.toDate();
//     String formattedDate = DateFormat('MMMM dd, yyyy').format(eventDateTime);
//     String formattedTime = DateFormat('h:mm a').format(eventDateTime);
//
//     return Card(
//       margin: const EdgeInsets.symmetric(vertical: 8.0),
//       shape: RoundedRectangleBorder(
//         borderRadius: BorderRadius.circular(16),
//       ),
//       elevation: 4,
//       child: GestureDetector(
//         child: ListTile(
//           leading: const Icon(Icons.event, size: 32),
//           title: Text(event.eventName),
//           subtitle: Text(formattedDate + '  ' + formattedTime),
//           trailing: const Icon(Icons.arrow_forward_ios),
//         ),
//         /*margin: const EdgeInsets.only(bottom: 16.0),
//       child: GestureDetector(
//         child: Padding(
//           padding: const EdgeInsets.all(16.0),
//           child: Column(
//             crossAxisAlignment: CrossAxisAlignment.start,
//             children: [
//               // Event Name
//               Text(
//                 event.eventName,
//                 style: const TextStyle(
//                   fontSize: 18,
//                   fontWeight: FontWeight.bold,
//                 ),
//               ),
//               const SizedBox(height: 8),
//               // Event Date and Time
//               Row(
//                 children: [
//                   const Icon(Icons.calendar_today,
//                       size: 16, color: Colors.grey),
//                   const SizedBox(width: 8),
//                   Text(
//                     'Date: $formattedDate',
//                     style: const TextStyle(fontSize: 14, color: Colors.grey),
//                   ),
//                 ],
//               ),
//               const SizedBox(height: 8),
//               Row(
//                 children: [
//                   const Icon(Icons.access_time, size: 16, color: Colors.grey),
//                   const SizedBox(width: 8),
//                   Text(
//                     'Time: $formattedTime',
//                     style: const TextStyle(fontSize: 14, color: Colors.grey),
//                   ),
//                 ],
//               ),
//               const SizedBox(height: 8),
//               // Event Type
//               Row(
//                 children: [
//                   const Icon(Icons.category, size: 16, color: Colors.grey),
//                   const SizedBox(width: 8),
//                   Text(
//                     'Type: ${event.eventType}',
//                     style: const TextStyle(fontSize: 14, color: Colors.grey),
//                   ),
//                 ],
//               ),
//               const SizedBox(height: 8),
//               // Event Location
//               Row(
//                 children: [
//                   const Icon(Icons.location_on, size: 16, color: Colors.grey),
//                   const SizedBox(width: 8),
//                   Text(
//                     'Location: ${event.location}',
//                     style: const TextStyle(fontSize: 14, color: Colors.grey),
//                   ),
//                 ],
//               ),
//             ],
//           ),
//         ),*/
//         onTap: () {
//           Navigator.push(
//               context,
//               MaterialPageRoute(
//                   builder: (context) => EventPage(
//                         event: event,
//                       )));
//         },
//       ),
//     );
//   }



  Widget _buildAnnouncements() {
    return Column(
      children: [
        const Divider(thickness: 1, height: 40),
        Text(
          "Club Announcements",
          style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
        ),
        Row(children: [
          /*if (isAdmin)
            IconButton(
                onPressed: () =>
                    _createAnnouncementDialog(context, widget.club.clubID),
                icon: Icon(Icons.add)),*/
          const SizedBox(height: 16),
          FutureBuilder<List<Map<String, dynamic>>>(
            future: _loadAnnouncements(),
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) {
                return const CircularProgressIndicator();
              } else if (snapshot.hasError) {
                print(snapshot.error);
                return const Text("Failed to load announcements.");
              } else if (!snapshot.hasData || snapshot.data!.isEmpty) {
                return const Text("No announcements available.");
              }
              final announcements = snapshot.data!;

              return Expanded(
                child: ListView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: announcements.length,
                  itemBuilder: (context, index) {
                    final rawTimestamp =
                        announcements[index]['timestamp']; // Firebase Timestamp
                    final DateTime dateTime =
                        rawTimestamp.toDate(); // Convert to DateTime
                    final String formattedTime =
                        DateFormat('MMM d, h:mm a').format(dateTime);
                    return Card(
                      margin: const EdgeInsets.symmetric(vertical: 8),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                      elevation: 2,
                      child: ListTile(
                        contentPadding: const EdgeInsets.all(16),
                        title: Text(
                          announcements[index]['title'],
                          style: Theme.of(context).textTheme.bodyLarge,
                        ),
                        subtitle: Text(
                          announcements[index]['content'],
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                        trailing: Text(
                            formattedTime, // Assuming createdAt is already formatted
                            style: Theme.of(context).textTheme.bodySmall),
                      ),
                    );
                  },
                ),
              );
            },
          )
        ]),
      ],
    );
  }

  Future<List<Map<String, dynamic>>>? _loadAnnouncements() {
    return ClubsCollection().getAnnouncements(widget.club.clubID);
  }
}
