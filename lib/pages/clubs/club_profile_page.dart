import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:fluttertoast/fluttertoast.dart';
import 'package:intl/intl.dart';
import 'package:uni_hub/components/club.dart';
import 'package:uni_hub/components/event.dart';
import 'package:uni_hub/components/join_request.dart';
import 'package:uni_hub/components/user.dart';
import 'package:uni_hub/pages/clubs/club_metrics_page.dart';
import 'package:uni_hub/pages/events/event_creation_page.dart';
import 'package:uni_hub/pages/events/event_page.dart';

import '../../components/notification_model.dart';
import '../../services/fcm.dart';
import 'club_management_page.dart';
import 'members_list_page.dart';

class ClubProfilePage extends StatefulWidget {
  final Club club;

  const ClubProfilePage({super.key, required this.club});

  @override
  State<ClubProfilePage> createState() => _ClubProfilePageState();
}

class _ClubProfilePageState extends State<ClubProfilePage> {
  bool hasNewAnnouncements = false;
  late String currentUserName;
  late int memberCount = widget.club.memberCount;
  String currentUserId = FirebaseAuth.instance.currentUser!.uid;
  bool requested = false;
  bool isMember = false;
  bool isAdmin = false;
  bool isMembershipLoading = false;
  List<Event> clubEvents = [];
  List<Event> pastEvents = [];
  bool isLoadingEvents = true;
  late Future<List<Map<String, dynamic>>> _announcementsFuture;
  Timer? _debounceTimer;
  String clubStatus = 'pending';

  @override
  void initState() {
    super.initState();
    _initializePage().then((_) => _loadClubEvents());
    _announcementsFuture =
        ClubsCollection().getAnnouncements(widget.club.clubID);
    _listenForNewAnnouncements();
  }

  void _listenForNewAnnouncements() {
    ClubsCollection()
        .clubsCollection
        .doc(widget.club.clubID)
        .collection('announcements')
        .orderBy('timestamp', descending: true)
        .limit(1)
        .snapshots()
        .listen((snapshot) {
      if (snapshot.docs.isNotEmpty) {
        final latestAnnouncement = snapshot.docs.first;
        final lastRead = DateTime.now().subtract(const Duration(days: 7));
        if (latestAnnouncement['timestamp'].toDate().isAfter(lastRead)) {
          setState(() => hasNewAnnouncements = true);
        }
      }
    });
  }

  Future<void> _initializePage() async {
    try {
      final List futures = await Future.wait([
        StudentUsersCollection().getUsername(currentUserId),
        ClubsCollection().getUserRoleInClub(widget.club.clubID, currentUserId),
        ClubsCollection().getClubData(widget.club.clubID),
        FirebaseFirestore.instance
            .collection('joinRequests')
            .where('userId', isEqualTo: currentUserId)
            .where('clubId', isEqualTo: widget.club.clubID)
            .get(),
        // Fetch club members count directly
        FirebaseFirestore.instance
            .collection('clubs')
            .doc(widget.club.clubID)
            .collection('clubMembers')
            .get()
            .then((snapshot) => snapshot.docs.length),
      ]);
      setState(() {
        currentUserName = futures[0];
        isMember = futures[1] == 'member';
        isAdmin = futures[1] == 'admin';
        memberCount = futures[4] ?? widget.club.memberCount;
        requested = futures[3].docs.isNotEmpty;
        clubStatus = futures[2]['status'] ?? widget.club.status;
      });
      print('$currentUserName\n$clubStatus\n$isAdmin\n$isMember');
    } catch (e) {
      _showErrorDialog("Failed to load club data: $e");
    }
  }

  Future<void> _loadClubEvents() async {
    setState(() => isLoadingEvents = true);
    try {
      final events = await EventCollection()
          .getEventsByClub(widget.club.clubID)
          .timeout(const Duration(seconds: 5));
      final now = DateTime.now();
      setState(() {
        clubEvents = _filterEvents(
            events.where((e) => e.eventDate.toDate().isAfter(now)).toList());
        pastEvents = _filterEvents(
            events.where((e) => e.eventDate.toDate().isBefore(now)).toList());
      });
    } catch (e) {
      Fluttertoast.showToast(msg: "Error loading events");
    } finally {
      if (mounted) setState(() => isLoadingEvents = false);
    }
  }

  List<Event> _filterEvents(List<Event> events) {
    return events
        .where((event) => event.isPublic || isMember || isAdmin)
        .toList();
  }

  Future<void> _toggleMembership() async {
    if (isMembershipLoading) return;
    setState(() => isMembershipLoading = true);
    if (_debounceTimer?.isActive ?? false)
      _debounceTimer!.cancel(); // to prevent multiple simultaneous clicks
    _debounceTimer = Timer(const Duration(milliseconds: 500), () async {
      try {
        if (clubStatus == "closed") {
          Fluttertoast.showToast(msg: "Club not accepting members");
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
        _showErrorDialog("Membership update failed");
      } finally {
        if (mounted) setState(() => isMembershipLoading = false);
      }
    });
  }

  Future<void> _confirmLeaveClub() async {
    final confirmLeave = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Confirm'),
        content: const Text('Are you sure you want to leave?'),
        actions: [
          ElevatedButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('No')),
          OutlinedButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Yes')),
        ],
      ),
    );
    if (confirmLeave == true) {
      try {
        final success = await ClubsCollection().removeUserFromClub(
          userID: currentUserId,
          clubID: widget.club.clubID,
        );
        if (success) {
          setState(() {
            isMember = false;
            memberCount--;
          });
          Fluttertoast.showToast(msg: 'Left the club');
        }
      } catch (e) {
        _showErrorDialog("Failed to leave club");
      }
    }
  }

  Future<void> _cancelJoinRequest() async {
    try {
      final success =
          await JoinRequest().undoRequest(widget.club.clubID, currentUserId);
      if (success) {
        setState(() => requested = false);
        Fluttertoast.showToast(msg: 'Request cancelled');
      }
    } catch (e) {
      _showErrorDialog("Failed to cancel request");
    }
  }

  Future<void> _addUserToClub() async {
    try {
      await ClubsCollection().addUserToClub(
        userID: currentUserId,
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
      _showErrorDialog("Failed to join club");
    }
  }

  Future<void> _sendJoinRequest() async {
    try {
      final success = await JoinRequest()
          .createJoinRequest(widget.club.clubID, currentUserId);
      await _sendNotification();
      if (success) {
        setState(() => requested = true);
        Fluttertoast.showToast(msg: 'Request sent, awaiting approval');
      }
    } catch (e) {
      _showErrorDialog("Failed to send request");
    }
  }

  Future<void> _sendNotification() async {
    try {
      final receiverId = widget.club.clubCreatorId;
      final currentUserName =
          await StudentUsersCollection().getUsername(currentUserId);
      final notificationDocRef =
          FirebaseFirestore.instance.collection('notifications').doc();
      NotificationModel.addNotification(
        NotificationModel(
            notificationID: notificationDocRef.id,
            senderId: currentUserId,
            receiverId: receiverId,
            type: 'join_request',
            timestamp: DateFormat('MMM d, yyyy, h:mm a').format(DateTime.now()),
            message: 'Join request for ${widget.club.clubName}',
            isRead: false,
            payload: {'clubId': widget.club.clubID}),
      );
      final receiverToken =
          await StudentUsersCollection().getFcmToken(receiverId);
      if (receiverToken.isNotEmpty) {
        await FCMService().sendNotificationViaFCM(
          receiverToken,
          'Join request for ${widget.club.clubName}',
          '$currentUserName has requested to join the club, ${widget.club.clubName}',
          {
            'type': 'join_request',
            'clubId': widget.club.clubID,
            'senderId': currentUserId
          },
        );
      }
    } catch (e) {
      print('Failed to send notification: $e');
    }
  }

  Future<void> _toggleClubStatus() async {
    try {
      final newStatus = clubStatus == 'closed' ? 'active' : 'closed';
      final success = await widget.club.updateStatus(newStatus);
      print(newStatus);
      if (success) {
        setState(() {
          clubStatus = newStatus;
        });
        Fluttertoast.showToast(
          msg: newStatus == 'closed' ? 'Membership closed' : 'Membership open',
          toastLength: Toast.LENGTH_SHORT,
          backgroundColor: Colors.black,
          textColor: Colors.white,
          fontSize: 14.0,
        );
      } else {
        _showErrorDialog("Failed to update status");
      }
    } catch (e) {
      _showErrorDialog("Error updating club status $e");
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
              onPressed: () => Navigator.pop(context), child: const Text('OK'))
        ],
      ),
    );
  }

  void _showAnnouncementsDialog() {
    setState(() => hasNewAnnouncements = false);
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text("Announcements"),
        contentPadding: const EdgeInsets.fromLTRB(24, 20, 24, 0),
        content: ConstrainedBox(
          constraints: BoxConstraints(
              maxHeight: MediaQuery.of(context).size.height * 0.6),
          child: FutureBuilder<List<Map<String, dynamic>>>(
            future: _announcementsFuture,
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) {
                return const Center(child: CircularProgressIndicator());
              } else if (snapshot.hasError) {
                return const Center(
                    child: Text("Failed to load announcements",
                        style: TextStyle(color: Colors.red)));
              } else if (!snapshot.hasData || snapshot.data!.isEmpty) {
                return const Center(child: Text("No announcements available"));
              }
              final announcements = snapshot.data!;
              return SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: announcements.map((announcement) {
                    final dateTime = announcement['timestamp'].toDate();
                    final formattedTime =
                        DateFormat('MMM d, h:mm a').format(dateTime);
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: Card(
                        elevation: 3,
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12)),
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(announcement['title'],
                                  style: Theme.of(context)
                                      .textTheme
                                      .titleMedium
                                      ?.copyWith(
                                          fontWeight: FontWeight.bold,
                                          color:
                                              Theme.of(context).primaryColor)),
                              const SizedBox(height: 8),
                              Text(announcement['content'],
                                  style:
                                      Theme.of(context).textTheme.bodyMedium),
                              const SizedBox(height: 12),
                              Align(
                                alignment: Alignment.bottomRight,
                                child: Text(formattedTime,
                                    style: Theme.of(context)
                                        .textTheme
                                        .bodySmall
                                        ?.copyWith(
                                            color: Colors.grey[600],
                                            fontStyle: FontStyle.italic)),
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                  }).toList(),
                ),
              );
            },
          ),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text("Close"))
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      floatingActionButton: (isAdmin || isMember)
          ? Padding(
              padding: const EdgeInsets.all(16.0),
              child: Semantics(
                label: 'Show announcements',
                child: Stack(
                  children: [
                    FloatingActionButton(
                        onPressed: _showAnnouncementsDialog,
                        child: const Icon(Icons.campaign)),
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
                              border:
                                  Border.all(color: Colors.white, width: 2)),
                        ),
                      ),
                  ],
                ),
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
                  ? Image.network(widget.club.clubImageUrl,
                      fit: BoxFit.cover,
                      errorBuilder: (_, __, ___) => const Icon(
                          Icons.broken_image,
                          size: 50,
                          color: Colors.grey))
                  : Image.asset('assets/defclubimg.jpg', fit: BoxFit.cover),
            ),
            pinned: true,
          ),
          SliverList(
            delegate: SliverChildListDelegate([
              Padding(
                padding: const EdgeInsets.all(16.0),
                child: Column(
                  children: [
                    Text(widget.club.clubName,
                        style: const TextStyle(
                            fontSize: 24, fontWeight: FontWeight.bold)),
                    Row(
                      children: [
                        Expanded(
                          child: Card(
                            elevation: 2,
                            shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(16)),
                            child: Padding(
                              padding: const EdgeInsets.all(16.0),
                              child: Text(
                                widget.club.clubDescription.isNotEmpty
                                    ? widget.club.clubDescription
                                    : "No description available",
                                style: Theme.of(context).textTheme.bodyLarge,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    OutlinedButton.icon(
                      onPressed: () => Navigator.push(
                          context,
                          MaterialPageRoute(
                              builder: (_) =>
                                  MembersListPage(clubID: widget.club.clubID))),
                      icon: const Icon(Icons.groups),
                      label: Text("$memberCount members"),
                    ),
                    const SizedBox(height: 10),
                    clubStatus == 'pending'
                        ? SizedBox.shrink()
                        : isAdmin
                            ? _buildAdminView()
                            : isMember
                                ? _buildMemberView()
                                : _buildNonMemberView(),
                    const Divider(thickness: 1, height: 40),
                    Row(
                      children: [
                        Expanded(
                            child: Text("Upcoming Events",
                                style: const TextStyle(
                                    fontSize: 22,
                                    fontWeight: FontWeight.bold))),
                        IconButton(
                            onPressed: _loadClubEvents,
                            icon: const Icon(Icons.refresh),
                            tooltip: 'Reload Events'),
                      ],
                    ),
                    const SizedBox(height: 16),
                    isLoadingEvents
                        ? const CircularProgressIndicator()
                        : clubEvents.isEmpty
                            ? const Text("No upcoming events available")
                            : ListView.builder(
                                shrinkWrap: true,
                                physics: const NeverScrollableScrollPhysics(),
                                itemCount: clubEvents.length,
                                itemBuilder: (context, index) =>
                                    _buildEventCard(clubEvents[index]),
                              ),
                    const Divider(thickness: 1, height: 40),
                    Row(children: [
                      Expanded(
                          child: Text("Past Events",
                              style: const TextStyle(
                                  fontSize: 22, fontWeight: FontWeight.bold)))
                    ]),
                    const SizedBox(height: 16),
                    pastEvents.isEmpty
                        ? const Text("No past events available")
                        : ListView.builder(
                            shrinkWrap: true,
                            physics: const NeverScrollableScrollPhysics(),
                            itemCount: pastEvents.length,
                            itemBuilder: (context, index) =>
                                _buildEventCard(pastEvents[index]),
                          ),
                  ],
                ),
              ),
            ]),
          ),
        ],
      ),
    );
  }

  Widget _buildEventCard(Event event) {
    final eventDateTime = event.eventDate.toDate();
    final formattedDate = DateFormat('MMMM dd, yyyy').format(eventDateTime);
    final formattedTime = DateFormat('h:mm a').format(eventDateTime);
    return Card(
      margin: const EdgeInsets.symmetric(vertical: 8.0),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      elevation: 4,
      child: GestureDetector(
        child: ListTile(
          leading: const Icon(Icons.event, size: 32),
          title: Text(event.eventName),
          subtitle: Text(
              "${event.isPublic ? 'Public' : 'Private'} Event\n$formattedDate at $formattedTime"),
          trailing: const Icon(Icons.arrow_forward_ios),
        ),
        onTap: () => Navigator.push(
            context,
            MaterialPageRoute(
                builder: (_) => EventPage(event: event, isAdmin: isAdmin))),
      ),
    );
  }

  Widget _buildAdminView() {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 16.0),
      child: widget.club.status == 'pending'
          ? const Text('this club is pending approval...',
              style: TextStyle(fontStyle: FontStyle.italic))
          : Wrap(
              spacing: 12.0,
              runSpacing: 12.0,
              alignment: WrapAlignment.center,
              children: [
                _buildAdminActionCard(
                    icon: Icons.manage_accounts,
                    label: 'Manage Club',
                    onTap: () => Navigator.push(
                        context,
                        MaterialPageRoute(
                            builder: (_) => ClubManagementPage(
                                clubId: widget.club.clubID)))),
                _buildAdminActionCard(
                  icon: Icons.event,
                  label: 'Add an Event',
                  onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                          builder: (_) => EventCreationPage(
                              clubID: widget.club.clubID))).then((value) {
                    if (value == true) _loadClubEvents();
                  }),
                ),
                _buildAdminActionCard(
                  icon: Icons.event,
                  label: 'View Club Metrics',
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => ClubMetricsPage(
                        clubId: widget.club.clubID,
                      ),
                    ),
                  ),
                ),
                _buildAdminActionCard(
                  icon: clubStatus == 'closed' ? Icons.lock_open : Icons.lock,
                  label: clubStatus == 'closed'
                      ? 'Open Membership'
                      : 'Close Membership',
                  onTap: _toggleClubStatus,
                ),
              ],
            ),
    );
  }

  Widget _buildAdminActionCard(
      {required IconData icon,
      required String label,
      required VoidCallback onTap}) {
    return Card(
      elevation: 4,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(16.0),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon,
                  size: 32, color: Theme.of(context).colorScheme.primary),
              const SizedBox(height: 8),
              Text(label,
                  style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: Theme.of(context).colorScheme.onSurface),
                  textAlign: TextAlign.center),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildMemberView() => Center(
        child: ElevatedButton.icon(
          onPressed: isMembershipLoading ? null : _toggleMembership,
          style: ElevatedButton.styleFrom(
              padding:
                  const EdgeInsets.symmetric(vertical: 12, horizontal: 24)),
          icon: isMembershipLoading
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(
                      color: Colors.white, strokeWidth: 2))
              : const Icon(Icons.person_remove),
          label: const Text("Leave Club", style: TextStyle(fontSize: 18)),
        ),
      );

  Widget _buildNonMemberView() => Center(
        child: ElevatedButton.icon(
          onPressed: isMembershipLoading ? null : _toggleMembership,
          icon: isMembershipLoading
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(
                      color: Colors.white, strokeWidth: 2))
              : Icon(!requested ? Icons.person_add : Icons.person_remove),
          label: Text(
              !requested
                  ? "Join Club"
                  : widget.club.isPublic
                      ? "Leave Club"
                      : "Undo Request",
              style: const TextStyle(fontSize: 18)),
        ),
      );
}
