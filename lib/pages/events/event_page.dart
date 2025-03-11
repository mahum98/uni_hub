import 'dart:io';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:fluttertoast/fluttertoast.dart';
import 'package:intl/intl.dart';
import 'package:path_provider/path_provider.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:uni_hub/components/club.dart';
import 'package:uni_hub/components/event.dart';
import 'package:uni_hub/components/user.dart';
import 'package:uni_hub/pages/events/chat_selection_screen.dart';
import 'package:uni_hub/pages/events/engagement.dart';
import 'package:uni_hub/pages/events/registered_users_page.dart';
import 'package:uni_hub/services/qr_scanner_screen.dart';
import '../tasks/manage_tasks_page.dart';
import 'package:pdf/widgets.dart' as pw;

class EventPage extends StatefulWidget {
  final Event event;
  final bool isAdmin;
  const EventPage({Key? key, required this.event, required this.isAdmin})
      : super(key: key);

  @override
  State<EventPage> createState() => _EventPageState();
}

class _EventPageState extends State<EventPage> {
  int registeredUsersCount = 0;
  final String userId = FirebaseAuth.instance.currentUser?.uid ?? '';
  bool isButtonDisabled = false;
  bool isPast = false;
  bool isRegistered = false;
  bool isEventHappening = false;
  bool attended = false;

  late ValueNotifier<int> _likeCount;
  late ValueNotifier<bool> _isLiked;

  @override
  void initState() {
    super.initState();
    _likeCount = ValueNotifier<int>(0);
    _isLiked = ValueNotifier<bool>(false);
    _initializePage();
    _checkEventTiming();
    _fetchEngagementData(); // Fetch like data asynchronously
  }

  @override
  void dispose() {
    _likeCount.dispose();
    _isLiked.dispose();
    super.dispose();
  }

  Future<void> _initializePage() async {
    await _fetchRegisteredUsersCount();
    await _checkUserRegistrationStatus();
  }

  Future<void> _fetchEngagementData() async {
    final likeCount = await EngagementsCollection().countEngagementsByType(
      eventID: widget.event.eventID,
      engagementType: 'like',
    );
    final isLiked = await EngagementsCollection().isLikedByUser(
      eventID: widget.event.eventID,
      userID: userId,
    );

    _likeCount.value = likeCount;
    _isLiked.value = isLiked;
  }

  void _checkEventTiming() {
    DateTime now = DateTime.now();
    DateTime eventStart = widget.event.eventDate.toDate();
    DateTime? eventEnd = widget.event.endDate?.toDate() ?? eventStart;

    if (!widget.event.isAllDay && widget.event.startTime != null) {
      eventStart = DateTime(
        eventStart.year,
        eventStart.month,
        eventStart.day,
        widget.event.startTime!.toDate().hour,
        widget.event.startTime!.toDate().minute,
      );
    }
    if (!widget.event.isAllDay && widget.event.endTime != null) {
      eventEnd = DateTime(
        eventEnd.year,
        eventEnd.month,
        eventEnd.day,
        widget.event.endTime!.toDate().hour,
        widget.event.endTime!.toDate().minute,
      );
    }

    setState(() {
      isPast = now.isAfter(eventEnd!);
      isEventHappening = now.isAfter(eventStart) && now.isBefore(eventEnd);
      print("Event Start: $eventStart, Event End: $eventEnd, Now: $now");
      print("isEventHappening: $isEventHappening, isPast: $isPast");
    });
  }

  Future<void> _fetchRegisteredUsersCount() async {
    try {
      registeredUsersCount = await _getRegisteredUsersCount();
      setState(() {});
    } catch (e) {
      Fluttertoast.showToast(
        msg: 'Error fetching registered users count: $e',
        toastLength: Toast.LENGTH_LONG,
      );
    }
  }

  Future<int> _getRegisteredUsersCount() async {
    try {
      final snapshot = await FirebaseFirestore.instance
          .collection('events')
          .doc(widget.event.eventID)
          .collection('registeredUsers')
          .get();
      return snapshot.size;
    } catch (e) {
      print("Error fetching registered users count: $e");
      return 0;
    }
  }

  Future<void> _checkUserRegistrationStatus() async {
    try {
      // Check if the user is actually registered (in 'registeredUsers' collection)
      final registeredSnapshot = await FirebaseFirestore.instance
          .collection('events')
          .doc(widget.event.eventID)
          .collection('registeredUsers')
          .doc(userId)
          .get();
      final isUserRegistered = registeredSnapshot.exists;
      final attended = registeredSnapshot.exists
          ? (registeredSnapshot.data() as Map<String, dynamic>)['attended'] ??
              false
          : false;

      // Check if the user has a pending request or is registered
      bool alreadyRegisteredOrRequested = await EventCollection()
          .isUserAlreadyRegisteredOrRequested(userId, widget.event);

      bool limitReached = widget.event.registrationLimit != null &&
          registeredUsersCount >= widget.event.registrationLimit!;

      setState(() {
        isRegistered = isUserRegistered;
        isButtonDisabled = alreadyRegisteredOrRequested || limitReached;
        this.attended = attended; // Store attended status
      });
    } catch (e) {
      Fluttertoast.showToast(
        msg: 'Error checking registration status: $e',
        toastLength: Toast.LENGTH_LONG,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    DateTime eventDateTime = widget.event.eventDate.toDate();
    String formattedDate = DateFormat('MMMM dd, yyyy').format(eventDateTime);
    String formattedTime = widget.event.isAllDay
        ? "All Day"
        : widget.event.startTime != null
            ? DateFormat('h:mm a').format(widget.event.startTime!.toDate())
            : "N/A";

    return Scaffold(
      body: CustomScrollView(
        slivers: [
          SliverAppBar(
            expandedHeight: 300.0,
            floating: false,
            pinned: true,
            flexibleSpace: FlexibleSpaceBar(
              title: Text(
                widget.event.eventName,
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  shadows: [
                    Shadow(
                      blurRadius: 10.0,
                      color: Colors.black45,
                      offset: Offset(1.0, 1.0),
                    ),
                  ],
                ),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
              background: Stack(
                fit: StackFit.expand,
                children: [
                  widget.event.eventImgUrl.isNotEmpty
                      ? Image.network(
                          widget.event.eventImgUrl,
                          fit: BoxFit.cover,
                          errorBuilder: (context, error, stackTrace) {
                            return Center(
                              child: Icon(
                                Icons.broken_image,
                                size: 50,
                                color: Colors.white54,
                              ),
                            );
                          },
                        )
                      : Image.asset(
                          'assets/pink_circle.png',
                          fit: BoxFit.cover,
                        ),
                  DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          Colors.transparent,
                          Colors.black.withOpacity(0.7),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
              centerTitle: true,
            ),
          ),
          SliverPadding(
            padding: EdgeInsets.symmetric(horizontal: 16, vertical: 16),
            sliver: SliverList(
              delegate: SliverChildListDelegate([
                _buildEventDetailsCard(formattedDate, formattedTime, context),
                SizedBox(height: 16),
                _buildClubAndOrganizerSection(context),
                SizedBox(height: 16),
                _buildEngagementSection(context),
                SizedBox(height: 16),
                if (widget.isAdmin) _buildAdminSection(context),
                SizedBox(height: 16),
                _buildDescriptionSection(),
                SizedBox(height: 16),
                _buildRegistrationButton(context),
                SizedBox(height: 16),
                if (!widget.isAdmin && isRegistered && isEventHappening)
                  _buildScanQrCodeButton(context),
                if (isPast && attended && !widget.isAdmin)
                  _buildFeedbackButton(context),
              ]),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildClubAndOrganizerSection(BuildContext context) {
    return Card(
      elevation: 4,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(15),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            FutureBuilder<String>(
              future: ClubsCollection().getClubName(widget.event.clubID),
              builder: (context, snapshot) {
                return Row(
                  children: [
                    Icon(Icons.group_work,
                        color: Theme.of(context).colorScheme.primary),
                    SizedBox(width: 8),
                    Text(
                      snapshot.data ?? "Club",
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                        color: Colors.black87,
                      ),
                    ),
                  ],
                );
              },
            ),
            Divider(height: 24, color: Colors.grey.shade300),
            FutureBuilder<String>(
              future: _fetchPosterUsername(),
              builder: (context, snapshot) {
                return Row(
                  children: [
                    Icon(Icons.person,
                        color: Theme.of(context).colorScheme.primary),
                    SizedBox(width: 8),
                    Text(
                      "Organized by ${snapshot.data ?? 'Unknown'}",
                      style: TextStyle(
                        fontSize: 16,
                        color: Colors.black87,
                      ),
                    ),
                  ],
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDescriptionSection() {
    return Card(
      elevation: 4,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(15),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              "About this Event",
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: Colors.black87,
              ),
            ),
            SizedBox(height: 12),
            Text(
              widget.event.description,
              style: TextStyle(
                fontSize: 16,
                color: Colors.black87,
                height: 1.5,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildEventDetailsCard(String formattedDate, String formattedTime, BuildContext context) {
    return Card(
      elevation: 4,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(15),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _detailRow(Icons.calendar_today, "Date", formattedDate),
            Divider(height: 24, color: Colors.grey.shade300),
            _detailRow(Icons.access_time, "Time", formattedTime),
            Divider(height: 24, color: Colors.grey.shade300),
            _detailRow(Icons.category, "Type", widget.event.eventType),
            Divider(height: 24, color: Colors.grey.shade300),
            _detailRow(Icons.location_on, "Location", widget.event.location),
            Divider(height: 24, color: Colors.grey.shade300),
            _detailRow(
              Icons.groups,
              "Registrations",
              widget.event.registrationLimit != null
                  ? "$registeredUsersCount / ${widget.event.registrationLimit}"
                  : "$registeredUsersCount (No Limit)",
            ),
            if (isPast) Divider(height: 24, color: Colors.grey.shade300),
            if (isPast)
              _detailRow(
                Icons.check_circle,
                "Attendance",
                "${widget.event.attendance} / $registeredUsersCount",
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildEngagementSection(BuildContext context) {
    return Card(
      elevation: 4,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(15),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            _buildLikeSection(),
            IconButton(
              icon: Icon(
                Icons.share_outlined,
                color: Theme.of(context).colorScheme.primary,
                size: 28,
              ),
              onPressed: () => _shareEvent(context),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildLikeSection() {
    return Row(
      children: [
        ValueListenableBuilder<bool>(
          valueListenable: _isLiked,
          builder: (context, isLiked, child) {
            return IconButton(
              icon: Icon(
                isLiked ? Icons.favorite : Icons.favorite_border,
                color: isLiked ? Colors.pink : Colors.grey,
                size: 28,
              ),
              onPressed: () async {
                // Update backend
                await EngagementsCollection()
                    .toggleLike(userID: userId, eventID: widget.event.eventID);
                // Refresh data
                await _fetchEngagementData();
              },
            );
          },
        ),
        ValueListenableBuilder<int>(
          valueListenable: _likeCount,
          builder: (context, likeCount, child) {
            return Text(
              "$likeCount Likes",
              style: TextStyle(
                color: Colors.grey[700],
                fontSize: 16,
              ),
            );
          },
        ),
      ],
    );
  }

  Widget _buildAdminSection(BuildContext context) {
    return Card(
      elevation: 4,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(15),
      ),
      child: Expanded(
        //padding: const EdgeInsets.all(12.0),
        child: Column(
          children: [
            _buildRegisteredUsersSection(),
            SizedBox(height: 12),
           !widget.event.happened?Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                ElevatedButton(
                  onPressed: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) =>
                          RegisteredUsersPage(event: widget.event),
                    ),
                  ),
                  child: Text("Manage"),
                ),
                ElevatedButton(
                  onPressed: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => ManageTasksPage(
                        clubId: widget.event.clubID,
                        eventId: widget.event.eventID,
                        isAdmin: widget.isAdmin,
                      ),
                    ),
                  ),
                  child: Text("Tasks"),
                ),
                ElevatedButton(
                  onPressed: _showQrCodeDialog,
                  child: Text("Show QR Code"),
                ),
              ],
            ):SizedBox.shrink(),
          ],
        ),
      ),
    );
  }

  // Remove _buildRegistrationRequestsSection completely

  Future<void> _approveRequest(String userId, String userName) async {
    try {
      await FirebaseFirestore.instance
          .collection('events')
          .doc(widget.event.eventID)
          .collection('registrationRequests')
          .doc(userId)
          .update({'status': 'approved'});

      await EventCollection().registerUserToEvent(
        widget.event.eventID,
        userId,
        userName,
      );

      await _addEventToCalendar(userId, widget.event);

      Fluttertoast.showToast(msg: 'Registration approved for $userName');
      await _fetchRegisteredUsersCount();
    } catch (e) {
      Fluttertoast.showToast(msg: 'Failed to approve registration: $e');
    }
  }

  Future<void> _rejectRequest(String userId) async {
    try {
      await FirebaseFirestore.instance
          .collection('events')
          .doc(widget.event.eventID)
          .collection('registrationRequests')
          .doc(userId)
          .update({'status': 'rejected'});
      Fluttertoast.showToast(msg: 'Registration rejected');
    } catch (e) {
      Fluttertoast.showToast(msg: 'Failed to reject registration: $e');
    }
  }

  void _showResponseDialog(String userName, Map<String, dynamic> answers) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Responses from $userName'),
        content: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: answers.entries.map((entry) {
              return Padding(
                padding: const EdgeInsets.symmetric(vertical: 4.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      entry.key,
                      style: TextStyle(fontWeight: FontWeight.bold),
                    ),
                    SizedBox(height: 4),
                    Text(
                      entry.value.toString(),
                      style: TextStyle(color: Colors.grey[700]),
                    ),
                  ],
                ),
              );
            }).toList(),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text('Close'),
          ),
        ],
      ),
    );
  }

  Widget _buildRegistrationButton(BuildContext context) {
    return ElevatedButton(
      onPressed: isButtonDisabled || isPast
          ? null
          : () async {
              await _handleRegistration();
            },
      style: ElevatedButton.styleFrom(
        minimumSize: Size(double.infinity, 50),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
        ),
      ),
      child: Text(
        isPast ? "Event Passed" : "Register Now",
        style: TextStyle(
          fontSize: 18,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }

  Widget _buildFeedbackButton(BuildContext context) {
    return ElevatedButton(
      onPressed: () {
        // Navigate to feedback page or show dialog (implement as needed)
        showDialog(
          context: context,
          builder: (context) => AlertDialog(
            title: Text('Give Feedback for ${widget.event.eventName}'),
            content: Text('Feedback form implementation goes here.'),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: Text('Close'),
              ),
            ],
          ),
        );
      },
      style: ElevatedButton.styleFrom(
        minimumSize: Size(double.infinity, 50),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
        ),
      ),
      child: Text(
        "Give Feedback",
        style: TextStyle(
          fontSize: 18,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }

  void _shareEvent(BuildContext context) {
    final deepLink = 'unihub://event/${widget.event.eventID}';
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => ChatSelectionScreen(deepLink: deepLink),
      ),
    );
  }

  Future<void> _handleRegistration() async {
    if (userId.isEmpty) {
      Fluttertoast.showToast(
        msg: 'User not logged in.',
        toastLength: Toast.LENGTH_LONG,
      );
      return;
    }
    setState(() {
      isButtonDisabled = true;
    });
    String userName = 'Unknown User';
    try {
      final userDoc = await FirebaseFirestore.instance
          .collection('users')
          .doc(userId)
          .get();
      userName = userDoc['username'] ?? 'Unknown User';
    } catch (e) {
      Fluttertoast.showToast(
        msg: 'Failed to fetch user details: $e',
        toastLength: Toast.LENGTH_LONG,
      );
      return;
    } finally {
      setState(() {
        isButtonDisabled = false;
      });
    }
    try {
      if (widget.event.registrationForm != null &&
          widget.event.registrationForm!.isNotEmpty) {
        await showDialog(
          context: context,
          builder: (context) => RegistrationFormDialog(
            eventID: widget.event.eventID,
            registrationForm: widget.event.registrationForm!,
            userID: userId,
            userName: userName,
          ),
        );
        Fluttertoast.showToast(
          msg: 'Registration request submitted. Awaiting approval.',
          toastLength: Toast.LENGTH_LONG,
        );
      } else {
        await EventCollection().registerUserToEvent(
          widget.event.eventID,
          userId,
          userName,
        );
        Fluttertoast.showToast(
          msg: 'Successfully Registered',
          toastLength: Toast.LENGTH_LONG,
        );
        await _fetchRegisteredUsersCount();
        await _addEventToCalendar(userId, widget.event);
      }
    } catch (e) {
      Fluttertoast.showToast(
        msg: 'Failed to register: $e',
        toastLength: Toast.LENGTH_LONG,
      );
    } finally {
      setState(() {
        isButtonDisabled = false;
      });
    }
    setState(() {
      isButtonDisabled = false;
    });
  }

  Future<void> _addEventToCalendar(String userId, Event event) async {
    try {
      final calendarRef = FirebaseFirestore.instance
          .collection('users')
          .doc(userId)
          .collection('calendar')
          .doc(event.eventID);

      String eventTime = event.isAllDay
          ? "All Day"
          : "${event.startTime?.toDate().toString().split(' ')[1].substring(0, 5) ?? 'N/A'} - ${event.endTime?.toDate().toString().split(' ')[1].substring(0, 5) ?? 'N/A'}";

      await calendarRef.set({
        'eventName': event.eventName,
        'eventTime': eventTime,
        'eventDate': event.eventDate,
        'eventId': event.eventID,
      });

      print('Event added to calendar for user $userId: ${event.eventName}');
    } catch (e) {
      print('Error adding event to calendar: $e');
      Fluttertoast.showToast(msg: 'Failed to add event to calendar: $e');
    }
  }

  Future<String> _fetchPosterUsername() async {
    return await StudentUsersCollection().getUsername(widget.event.postedBy);
  }

  Widget _buildRegisteredUsersSection() {
    return FutureBuilder<int>(
      future: _getRegisteredUsersCount(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return Center(child: const CircularProgressIndicator());
        }
        if (snapshot.hasError) {
          return Text("Error: ${snapshot.error}");
        }

        final count = snapshot.data ?? 0;
        return Row(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          children: [
            Text(
              "Registered Users: $count",
              style: TextStyle(
                fontSize: 18,
                color: count > 0
                    ? Theme.of(context).colorScheme.primary
                    : Theme.of(context).disabledColor,
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _detailRow(IconData icon, String label, String value) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 24, color: Theme.of(context).colorScheme.primary),
        SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label, style: TextStyle(fontWeight: FontWeight.bold)),
              SizedBox(height: 4),
              Text(
                value,
                style: TextStyle(color: Colors.grey[700]),
                overflow: TextOverflow.ellipsis,
                maxLines: 2,
              ),
            ],
          ),
        ),
      ],
    );
  }

  Future<void> _downloadQrCodeAsPdf(String? qrCode) async {
    if (qrCode == null) {
      Fluttertoast.showToast(msg: 'No QR code available for this event');
      return;
    }

    try {
      final pdf = pw.Document();
      pdf.addPage(
        pw.Page(
          build: (pw.Context context) {
            return pw.Center(
              child: pw.BarcodeWidget(
                data: qrCode,
                barcode: pw.Barcode.qrCode(),
                width: 100,
                height: 100,
              ),
            );
          },
        ),
      );

      final directory = await getExternalStorageDirectory();
      final downloadsDir = Directory('${directory!.path}/Downloads');
      if (!await downloadsDir.exists()) {
        await downloadsDir.create(recursive: true);
      }
      final filePath = '${downloadsDir.path}/${widget.event.eventID}_qr.pdf';
      final file = File(filePath);
      await file.writeAsBytes(await pdf.save());

      Fluttertoast.showToast(msg: 'QR Code saved as PDF to: $filePath');
    } catch (e) {
      Fluttertoast.showToast(msg: 'Failed to download QR code as PDF: $e');
    }
  }

  Future<void> _showQrCodeDialog() async {
    // Fetch the latest event data from Firestore to ensure qrCode is up-to-date
    try {
      final eventSnapshot = await FirebaseFirestore.instance
          .collection('events')
          .doc(widget.event.eventID)
          .get();
      final updatedEvent = Event.fromFirestore(eventSnapshot);
      final qrCode = updatedEvent.qrCode;

      showDialog(
        context: context,
        builder: (context) => AlertDialog(
          title: Text('QR Code for ${widget.event.eventName}'),
          content: SizedBox(
            width: 300,
            height: 300,
            child: qrCode != null
                ? QrImageView(
                    data: qrCode,
                    version: QrVersions.auto,
                    size: 300.0,
                  )
                : Center(
                    child: Text('No QR code available for this event'),
                  ),
          ),
          actions: [
            TextButton(
              onPressed: () {
                _downloadQrCodeAsPdf(qrCode);
                Navigator.pop(context);
              },
              child: Text('Download as PDF'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text('Close'),
            ),
          ],
        ),
      );
    } catch (e) {
      Fluttertoast.showToast(msg: 'Error fetching QR code: $e');
    }
  }

  Widget _buildScanQrCodeButton(BuildContext context) {
    return Card(
      elevation: 4,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(15),
      ),
      child: Padding(
        padding: const EdgeInsets.all(12.0),
        child: ElevatedButton(
          onPressed: _scanQrCode,
          child: const Text('Scan QR Code for Attendance'),
        ),
      ),
    );
  }

  void _scanQrCode() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => QrScannerScreen(
          eventId: widget.event.eventID,
          onAttendanceMarked: () {
            Fluttertoast.showToast(msg: 'Attendance marked successfully!');
            setState(() {});
          },
        ),
      ),
    );
  }
}

class RegistrationFormDialog extends StatefulWidget {
  final String eventID;
  final List<Map<String, dynamic>> registrationForm;
  final String userID;
  final String userName;

  RegistrationFormDialog({
    required this.eventID,
    required this.registrationForm,
    required this.userID,
    required this.userName,
  });

  @override
  _RegistrationFormDialogState createState() => _RegistrationFormDialogState();
}

class _RegistrationFormDialogState extends State<RegistrationFormDialog> {
  final _formKey = GlobalKey<FormState>();
  final Map<String, dynamic> _answers = {};

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Registration Form'),
      content: Form(
        key: _formKey,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: widget.registrationForm.map((field) {
              return Padding(
                padding: const EdgeInsets.symmetric(vertical: 8.0),
                child: _buildFormField(field),
              );
            }).toList(),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        ElevatedButton(
          onPressed: () async {
            if (_formKey.currentState!.validate()) {
              _formKey.currentState!.save();

              await EventCollection().submitRegistrationRequest(
                widget.eventID,
                widget.userID,
                widget.userName,
                _answers,
              );
              Fluttertoast.showToast(
                  msg: 'Request sent for approval!',
                  toastLength: Toast.LENGTH_LONG);

              Navigator.pop(context);
            }
          },
          child: const Text('Submit'),
        ),
      ],
    );
  }

  Widget _buildFormField(Map<String, dynamic> field) {
    switch (field['type']) {
      case 'text':
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              field['question'],
              style: const TextStyle(),
            ),
            SizedBox(height: 8),
            TextFormField(
              decoration: InputDecoration(
                border: OutlineInputBorder(),
              ),
              validator: (value) {
                if (value == null || value.isEmpty) {
                  return 'Please answer this question';
                }
                return null;
              },
              onSaved: (value) {
                _answers[field['question']] = value;
              },
            ),
          ],
        );
      case 'checkbox':
        return CheckboxListTile(
          title: Text(field['question']),
          value: _answers[field['question']] ?? false,
          onChanged: (bool? value) {
            setState(() {
              _answers[field['question']] = value ?? false;
            });
          },
        );
      default:
        return Container();
    }
  }
}
