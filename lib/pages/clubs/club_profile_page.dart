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
      floatingActionButton: (isAdmin || isMember)
          ? Padding(
              padding: const EdgeInsets.all(16.0),
              child: Stack(
                children: [
                  FloatingActionButton(
                    onPressed: _showAnnouncementsDialog,
                    child: const Icon(Icons.campaign),
                  ),
                  if (hasNewAnnouncements)
                    Positioned(
                      right: 0,
                      top: 0,
                      child: Container(
                        width: 16,
                        height: 16,
                        decoration: BoxDecoration(
                          color: Colors.red,
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: Colors.white,
                            width: 2,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            )
          : null,
      floatingActionButtonLocation: FloatingActionButtonLocation.endTop,
      body: CustomScrollView(
        slivers: [
          SliverAppBar(
            expandedHeight: 200.0,
            flexibleSpace: FlexibleSpaceBar(
              background: widget.club.clubImageUrl.isNotEmpty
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
                      'assets/defclubimg.png', // Fallback image
                      fit: BoxFit.cover,
                    ),
            ),
            pinned: true,
          ),
          SliverList(
            delegate: SliverChildListDelegate(
              [
                Padding(
                  padding: const EdgeInsets.all(16.0),
                  child: Column(
                    children: [
                      Text((widget.club.clubName),
                          style: TextStyle(
                              fontSize: 24, fontWeight: FontWeight.bold)),
                      // Club Description
                      Row(
                        children: [
                          Expanded(
                            child: Card(
                              elevation: 2,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(16),
                              ),
                              child: Padding(
                                padding: const EdgeInsets.all(16.0),
                                child: Text(
                                  widget.club.clubDescription.isNotEmpty
                                      ? widget.club.clubDescription
                                      : "No description available.",
                                  style: Theme.of(context).textTheme.bodyLarge,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      OutlinedButton.icon(
                        style: ElevatedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(
                              vertical: 10, horizontal: 14),
                        ),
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
                        label: Text("$memberCount members"),
                      ),
                      const SizedBox(height: 10),
                      (isAdmin)
                          ? _buildAdminView()
                          : (isMember)
                              ? _buildMemberView()
                              : _buildNonMemberView(),
                      const Divider(thickness: 1, height: 40),
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              "Upcoming Events",
                              style: TextStyle(
                                  fontSize: 22, fontWeight: FontWeight.bold),
                            ),
                          ),
                          IconButton(
                            onPressed: _loadClubEvents,
                            icon: Icon(Icons.refresh),
                            tooltip: 'Reload Events',
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      isLoadingEvents
                          ? const CircularProgressIndicator()
                          : clubEvents.isEmpty
                              ? const Text("No upcoming events available.")
                              : ListView.builder(
                                  shrinkWrap: true,
                                  //scrollDirection: Axis.horizontal,
                                  physics: const NeverScrollableScrollPhysics(),
                                  itemCount: clubEvents.length,
                                  itemBuilder: (context, index) {
                                    if (!isMember &&
                                        !isAdmin &&
                                        !clubEvents[index].isPublic) {
                                    } else
                                      return _buildEventCard(clubEvents[index]);
                                    return null;
                                  },
                                ),
                      const Divider(thickness: 1, height: 40),
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              "Past Events",
                              style: TextStyle(
                                  fontSize: 22, fontWeight: FontWeight.bold),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      pastEvents.isEmpty
                          ? const Text("No past events available.")
                          : ListView.builder(
                              shrinkWrap: true,
                              physics: const NeverScrollableScrollPhysics(),
                              itemCount: pastEvents.length,
                              itemBuilder: (context, index) {
                                if (!isMember &&
                                    !isAdmin &&
                                    !pastEvents[index].isPublic) {
                                  return SizedBox.shrink();
                                } else
                                  return _buildEventCard(pastEvents[index]);
                              },
                            ),
                      // if (isAdmin) _buildJoinRequests(),
                      //if (isAdmin || isMember) _buildAnnouncements(),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEventCard(Event event) {
    DateTime eventDateTime = event.eventDate.toDate();
    String formattedDate = DateFormat('MMMM dd, yyyy').format(eventDateTime);
    String formattedTime = DateFormat('h:mm a').format(eventDateTime);

    return Card(
      margin: const EdgeInsets.symmetric(vertical: 8.0),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
      ),
      elevation: 4,
      child: GestureDetector(
        child: ListTile(
          leading: const Icon(Icons.event, size: 32),
          title: Text(event.eventName),
          subtitle: Text(
            "${event.isPublic ? 'Public' : 'Private'} Event\n$formattedDate at $formattedTime",
          ),
          trailing: const Icon(Icons.arrow_forward_ios),
        ),
        onTap: () {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (context) => EventPage(event: event, isAdmin: isAdmin),
            ),
          );
        },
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

  Widget _buildAdminView() {
    return Center(
      child: Row(
        children: [
          IconButton(
            style: ButtonStyle(
              shadowColor: WidgetStatePropertyAll(Colors.black26),
              backgroundColor: WidgetStatePropertyAll(
                  Theme.of(context).colorScheme.onPrimary),
              elevation: WidgetStatePropertyAll(2),
              iconColor:
                  WidgetStatePropertyAll(Theme.of(context).colorScheme.primary),
            ),
            onPressed: () => {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) =>
                      ClubManagementPage(clubID: widget.club.clubID),
                ),
              )
            },
            tooltip: "Manage Club",
            icon: Icon(Icons.manage_accounts),
          ),
          IconButton(
            style: ButtonStyle(
              shadowColor: WidgetStatePropertyAll(Colors.black26),
              backgroundColor: WidgetStatePropertyAll(
                  Theme.of(context).colorScheme.onPrimary),
              elevation: WidgetStatePropertyAll(2),
              iconColor:
                  WidgetStatePropertyAll(Theme.of(context).colorScheme.primary),
            ),
            onPressed: () => {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) =>
                      EventManagementPage(clubID: widget.club.clubID),
                ),
              )
            },
            tooltip: "Manage Events",
            icon: Icon(Icons.event_available),
          ),
          ElevatedButton.icon(
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) =>
                      EventCreationPage(clubID: widget.club.clubID),
                ),
              ).then((value) {
                if (value == true) {
                  _loadClubEvents();
                }
              });
            },
            icon: const Icon(Icons.event),
            label: const Text("Add an Event"),
          ),
        ],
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
            : Icon(Icons.person_remove),
        label: Text(
          "Leave Club",
          style: const TextStyle(fontSize: 18),
        ),
      ),
    );
  }

  Widget _buildNonMemberView() {
    debugPrint('isMembershipLoading: $isMembershipLoading');
    debugPrint('requested: $requested');
    debugPrint('widget.club.isPublic: ${widget.club.isPublic}');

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
            : Icon(!requested ? Icons.person_add : Icons.person_remove),
        label: Text(
          !requested
              ? "Join Club"
              : widget.club.isPublic
                  ? "Leave Club"
                  : "Undo Request",
          style: const TextStyle(fontSize: 18),
        ),
      ),
    );
  }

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
