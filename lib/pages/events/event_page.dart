import 'dart:io';

import 'package:photo_manager/photo_manager.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:fluttertoast/fluttertoast.dart';
import 'package:intl/intl.dart';
import 'package:path_provider/path_provider.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:uni_hub/components/club.dart';
import 'package:uni_hub/components/event.dart';
import 'package:uni_hub/components/user.dart';
import 'package:uni_hub/pages/events/chat_selection_screen.dart';
import 'package:uni_hub/pages/events/engagement.dart';
import 'package:uni_hub/pages/events/event_creation_page.dart';
import 'package:uni_hub/pages/events/registered_users_page.dart';
import 'package:uni_hub/services/qr_scanner_screen.dart';
import '../tasks/manage_tasks_page.dart';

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
  bool isRegistered = false; // Track if user is registered
  bool isEventHappening = false;

  @override
  void initState() {
    super.initState();
    _initializePage();
    _checkEventTiming();
    //isPast = widget.event.eventDate.toDate().isBefore(DateTime.now());
  }

  Future<void> _initializePage() async {
    await _fetchRegisteredUsersCount();
    await _checkUserRegistrationStatus();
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

  Future<void> _checkUserRegistrationStatus() async {
    try {
      bool alreadyRegisteredOrRequested =
      await EventCollection().isUserAlreadyRegisteredOrRequested(
        userId,
        widget.event,
      );

      bool limitReached = widget.event.registrationLimit != null &&
          registeredUsersCount >= widget.event.registrationLimit!;

      setState(() {
        isButtonDisabled = alreadyRegisteredOrRequested || limitReached;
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
        : DateFormat('h:mm a').format(eventDateTime);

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
                    Icon(Icons.group_work, color: Theme
                        .of(context)
                        .colorScheme
                        .primary),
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
                    Icon(Icons.person, color: Theme
                        .of(context)
                        .colorScheme
                        .primary),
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

  Widget _buildEventDetailsCard(String formattedDate, String formattedTime,
      BuildContext context) {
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
                color: Theme
                    .of(context)
                    .colorScheme
                    .primary,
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
    return FutureBuilder<bool>(
      future: EngagementsCollection().isLikedByUser(
        eventID: widget.event.eventID,
        userID: userId,
      ),
      builder: (context, snapshot) {
        bool isLiked = snapshot.data ?? false;
        return Row(
          children: [
            IconButton(
              icon: Icon(
                isLiked ? Icons.favorite : Icons.favorite_border,
                color: isLiked ? Colors.pink : Colors.grey,
                size: 28,
              ),
              onPressed: () async {
                await EngagementsCollection().toggleLike(
                  eventID: widget.event.eventID,
                  userID: userId,
                );
                setState(() {});
              },
            ),
            FutureBuilder<int>(
              future: EngagementsCollection().countEngagementsByType(
                eventID: widget.event.eventID,
                engagementType: 'like',
              ),
              builder: (context, snapshot) {
                int likesCount = snapshot.data ?? 0;
                return Text(
                  "$likesCount Likes",
                  style: TextStyle(
                    color: Colors.grey[700],
                    fontSize: 16,
                  ),
                );
              },
            ),
          ],
        );
      },
    );
  }

  Widget _buildAdminSection(BuildContext context) {
    return Card(
      elevation: 4,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(15),
      ),
      child: Padding(
        padding: const EdgeInsets.all(12.0),
        child: Column(
          children: [
            _buildRegisteredUsersSection(),
            SizedBox(height: 12),
            ElevatedButton(
              onPressed: _showQrCodeDialog,
              child: const Text('Show QR Code'),
            ),
          ],
        ),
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
          builder: (context) =>
              RegistrationFormDialog(
                eventID: widget.event.eventID,
                registrationForm: widget.event.registrationForm!,
                userID: userId,
                userName: userName,
              ),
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
        await _fetchRegisteredUsersCount(); // Refresh the count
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

  Future<String> _fetchPosterUsername() async {
    return await StudentUsersCollection().getUsername(widget.event.postedBy);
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
            TextButton(
              onPressed: count > 0
                  ? () =>
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) =>
                          RegisteredUsersPage(event: widget.event),
                    ),
                  )
                  : null,
              child: Text(
                "Registered Users: $count",
                style: TextStyle(
                  fontSize: 18,
                  color: count > 0
                      ? Theme
                      .of(context)
                      .colorScheme
                      .primary
                      : Theme
                      .of(context)
                      .disabledColor,
                ),
              ),
            ),
            IconButton(
              onPressed: () =>
                  Navigator.push(
                      context,
                      MaterialPageRoute(
                          builder: (context) =>
                              ManageTasksPage(
                                clubId: widget.event.clubID,
                                eventId: widget.event.eventID,
                                isAdmin: widget.isAdmin,
                              ))),
              icon: Icon(Icons.checklist),
              tooltip: "manage tasks",
            ),
            IconButton(
                onPressed: () =>
                    Navigator.push(
                        context,
                        MaterialPageRoute(
                            builder: (context) =>
                                EventCreationPage(
                                    clubID: widget.event.clubID))),
                icon: Icon(Icons.edit))
          ],
        );
      },
    );
  }

  Widget _detailRow(IconData icon, String label, String value) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 24, color: Theme
            .of(context)
            .colorScheme
            .primary),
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
                maxLines: 2, // Prevents overflow by wrapping text to two lines
              ),
            ],
          ),
        ),
      ],
    );
  }

  // Show QR Code Dialog for Admins
  void _showQrCodeDialog() {
    showDialog(
      context: context,
      builder: (context) =>
          AlertDialog(
            title: const Text('Attendance QR Code'),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                widget.event.qrCodeUrl != null
                    ? Image.network(
                    widget.event.qrCodeUrl!, width: 200, height: 200)
                    : QrImageView(
                  data: widget.event.eventID,
                  version: QrVersions.auto,
                  size: 200.0,
                ),
                const SizedBox(height: 10),
                ElevatedButton(
                  onPressed: _downloadQrCode,
                  child: const Text('Download QR Code'),
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Close'),
              ),
            ],
          ),
    );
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

  Future<void> _downloadQrCode() async {
    try {
      // Request permissions (photos for Android 13+, storage for older)
      final permissionState = await PhotoManager.requestPermissionExtend();
      if (!permissionState.hasAccess) {
        Fluttertoast.showToast(msg: 'Storage permission denied');
        return;
      }

      // Generate QR code
      final qrValidationResult = QrValidator.validate(
        data: widget.event.eventID,
        version: QrVersions.auto,
        errorCorrectionLevel: QrErrorCorrectLevel.L,
      );
      final qrCode = qrValidationResult.qrCode;
      final painter = QrPainter.withQr(
        qr: qrCode!,
        dataModuleStyle: const QrDataModuleStyle(color: Colors.black),
        eyeStyle: const QrEyeStyle(color: Colors.black),
      );
      final picData = await painter.toImageData(200);
      final qrImage = picData!.buffer.asUint8List();

      // Save to temporary directory
      final directory = await getTemporaryDirectory();
      final filePath = '${directory.path}/${widget.event.eventID}_qr.png';
      final file = File(filePath);
      await file.writeAsBytes(qrImage);

      // // Save to gallery using photo_manager
      // final asset = await PhotoManager.editor.saveImage(
      //   qrImage,
      //   filename: '${widget.event.eventID}_qr.png',
      // );

      // if (asset != null) {
      //   Fluttertoast.showToast(msg: 'QR Code saved to gallery!');
      // } else {
      //   Fluttertoast.showToast(msg: 'Failed to save QR code to gallery');
      // }
    } catch (e) {
      Fluttertoast.showToast(msg: 'Failed to download QR code: $e');
    }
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