import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_analytics/firebase_analytics.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import 'package:flutter_rating_bar/flutter_rating_bar.dart';
import 'package:fluttertoast/fluttertoast.dart';
import 'package:intl/intl.dart';
import 'package:path_provider/path_provider.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:qr_flutter/qr_flutter.dart';
import 'package:uni_hub/components/club.dart';
import 'package:uni_hub/components/event.dart';
import 'package:uni_hub/components/user.dart';
import 'package:uni_hub/pages/events/chat_selection_screen.dart';
import 'package:uni_hub/pages/events/engagement.dart';
import 'package:uni_hub/pages/events/event_creation_page.dart';
import 'package:uni_hub/pages/events/event_metrics_page.dart';
import 'package:uni_hub/pages/events/registered_users_page.dart';
import 'package:uni_hub/services/fcm.dart';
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
  late ValueNotifier<int> registeredUsersCount;
  final String userId = FirebaseAuth.instance.currentUser?.uid ?? '';
  final ValueNotifier<bool> isButtonDisabled = ValueNotifier<bool>(false);
  bool isPast = false;
  bool isRegistered = false;
  bool isEventHappening = false;
  bool attended = false;
  late ValueNotifier<int> _likeCount;
  late ValueNotifier<bool> _isLiked;
  DateTime? _lastTimingCheck;
  static const Duration _timingDebounce = Duration(seconds: 1);

  @override
  void initState() {
    super.initState();
    registeredUsersCount = ValueNotifier<int>(0);
    _likeCount = ValueNotifier<int>(0);
    _isLiked = ValueNotifier<bool>(false);
    _initializePage();
    _checkEventTiming();
    _fetchRegisteredUsersCount();
    _fetchEngagementData();
    print('Event image URL: ${widget.event.eventImgUrl}');
  }

  @override
  void dispose() {
    registeredUsersCount.dispose();
    _likeCount.dispose();
    _isLiked.dispose();
    isButtonDisabled.dispose();
    super.dispose();
  }

  Future<void> _initializePage() async {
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

  Future<void> _fetchRegisteredUsersCount() async {
    try {
      final regs = await _getRegisteredUsersCount();
      registeredUsersCount.value = regs;
    } catch (e) {
      Fluttertoast.showToast(msg: 'Error fetching registered users: $e');
    }
  }

  Future<int> _getRegisteredUsersCount() async {
    final snapshot = await FirebaseFirestore.instance
        .collection('events')
        .doc(widget.event.eventID)
        .collection('registeredUsers')
        .get();
    return snapshot.docs.length;
  }

  Future<void> _checkUserRegistrationStatus() async {
    try {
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
      bool alreadyRegisteredOrRequested = await EventCollection()
          .isUserAlreadyRegisteredOrRequested(userId, widget.event);
      bool limitReached = widget.event.registrationLimit != null &&
          registeredUsersCount.value >= widget.event.registrationLimit!;

      isButtonDisabled.value =
          alreadyRegisteredOrRequested || limitReached || isUserRegistered;
      isRegistered = isUserRegistered;
      this.attended = attended;
    } catch (e) {
      Fluttertoast.showToast(msg: 'Error checking registration status: $e');
    }
  }

  void _checkEventTiming() {
    if (_lastTimingCheck != null &&
        DateTime.now().difference(_lastTimingCheck!) < _timingDebounce) {
      return;
    }
    DateTime now = DateTime.now();
    DateTime eventStart = widget.event.eventDate.toDate();
    DateTime eventEnd = widget.event.endDate.toDate();
    setState(() {
      isPast = now.isAfter(eventEnd);
      isEventHappening = now.isAfter(eventStart) && now.isBefore(eventEnd);
      _lastTimingCheck = DateTime.now();
    });
  }

  @override
  Widget build(BuildContext context) {
    DateTime eventStart = widget.event.eventDate.toDate();
    DateTime eventEnd = widget.event.endDate.toDate();
    String formattedDate = DateFormat('MMMM dd, yyyy').format(eventStart);
    String formattedTime = widget.event.isAllDay
        ? "All Day"
        : "${DateFormat('h:mm a').format(eventStart)} - ${DateFormat('h:mm a').format(eventEnd)}";

    return Scaffold(
      body: CustomScrollView(
        slivers: [
          SliverAppBar(
            actions: [
              IconButton(
                icon: const Icon(Icons.refresh),
                onPressed: () {
                  _initializePage();
                  _checkEventTiming();
                  _fetchRegisteredUsersCount();
                  _fetchEngagementData();
                },
                tooltip: 'Refresh friends list',
              ),
            ],
            expandedHeight: 300.0,
            floating: false,
            pinned: true,
            flexibleSpace: FlexibleSpaceBar(
              title: Text(
                widget.event.eventName,
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 20,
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
                          loadingBuilder: (context, child, loadingProgress) {
                            if (loadingProgress == null) return child;
                            return Center(
                              child: CircularProgressIndicator(
                                valueColor: AlwaysStoppedAnimation<Color>(
                                    Colors.white54),
                              ),
                            );
                          },
                          errorBuilder: (context, error, stackTrace) {
                            return _imageFallback();
                          },
                        )
                      : Image.asset(
                          'assets/pink_circle.png',
                          fit: BoxFit.cover,
                          errorBuilder: (context, error, stackTrace) {
                            return _imageFallback();
                          },
                        ),
                  DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          Colors.transparent,
                          Colors.black.withValues(alpha: 0.7),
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
            padding: const EdgeInsets.all(16.0),
            sliver: SliverList(
              delegate: SliverChildListDelegate([
                _buildEventDetailsCard(formattedDate, formattedTime),
                const SizedBox(height: 16),
                _buildClubAndOrganizerSection(),
                const SizedBox(height: 16),
                _buildEngagementSection(),
                const SizedBox(height: 16),
                if (widget.isAdmin) _buildAdminSection(),
                const SizedBox(height: 16),
                _buildDescriptionSection(),
                const SizedBox(height: 16),
                _buildRegistrationButton(),
                const SizedBox(height: 16),
                if (!widget.isAdmin && isRegistered && isEventHappening)
                  _buildScanQrCodeButton(),
                if (isPast && attended && !widget.isAdmin)
                  _buildFeedbackButton(),
              ]),
            ),
          ),
        ],
      ),
    );
  }

  Widget _imageFallback() {
    return Container(
      color: Colors.white54,
      child: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.broken_image, size: 60, color: Colors.white54),
          ],
        ),
      ),
    );
  }

  Widget _buildEventDetailsCard(String formattedDate, String formattedTime) {
    DateTime eventStart = widget.event.eventDate.toDate();
    DateTime eventEnd = widget.event.endDate.toDate();
    bool isMultiDay = !CompareDateOnly(eventStart).isSameDay(eventEnd);
    String startDate = DateFormat('MMMM dd, yyyy').format(eventStart);
    String endDate = DateFormat('MMMM dd, yyyy').format(eventEnd);
    String dateDisplay = isMultiDay ? "$startDate - $endDate" : startDate;

    String durationDisplay;
    if (widget.event.isAllDay) {
      durationDisplay = '-';
    } else if (isMultiDay) {
      double dailyHours = eventEnd.hour -
          eventStart.hour +
          (eventEnd.minute - eventStart.minute) / 60;
      if (dailyHours < 0) dailyHours += 24; // Handle overnight events
      durationDisplay = '${dailyHours.toInt()} hrs daily';
    } else {
      double duration = widget.event.duration.toDouble();
      durationDisplay = '$duration hrs';
    }

    return Card(
      elevation: 4,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(15),
      ),
      child: Padding(
        padding: const EdgeInsets.all(20.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _detailRow(Icons.calendar_today, "Date", dateDisplay),
            Divider(height: 24, color: Colors.grey.shade300),
            _detailRow(Icons.access_time, "Time", formattedTime),
            Divider(height: 24, color: Colors.grey.shade300),
            _detailRow(Icons.timelapse, "Duration", durationDisplay),
            Divider(height: 24, color: Colors.grey.shade300),
            _detailRow(Icons.category, "Type", widget.event.eventType),
            Divider(height: 24, color: Colors.grey.shade300),
            _detailRow(Icons.location_on, "Location", widget.event.location),
            Divider(height: 24, color: Colors.grey.shade300),
            _detailRow(
              Icons.groups,
              "Registrations",
              widget.event.registrationLimit != null
                  ? "${registeredUsersCount.value} / ${widget.event.registrationLimit}"
                  : "${registeredUsersCount.value}",
            ),
            if (isPast) Divider(height: 24, color: Colors.grey.shade300),
            if (isPast)
              _detailRow(
                Icons.check_circle,
                "Attendance",
                "${widget.event.attendance} / ${registeredUsersCount.value}",
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildClubAndOrganizerSection() {
    return Card(
      elevation: 6,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      child: Padding(
        padding: const EdgeInsets.all(20.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            FutureBuilder<String>(
              future: ClubsCollection().getClubName(widget.event.clubID),
              builder: (context, snapshot) {
                return _detailRow(
                  Icons.group_work,
                  "Club",
                  snapshot.data ?? "Unknown Club",
                );
              },
            ),
            const Divider(height: 20, thickness: 1, color: Colors.grey),
            FutureBuilder<String>(
              future: _fetchPosterUsername(),
              builder: (context, snapshot) {
                return _detailRow(
                  Icons.person,
                  "Organizer",
                  snapshot.data ?? "Unknown",
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildEngagementSection() {
    return Card(
      elevation: 6,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            _buildLikeSection(),
            IconButton(
              icon: Icon(
                Icons.share_outlined,
                color: Theme.of(context).primaryColor,
                size: 30,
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
                color: isLiked ? Colors.redAccent : Colors.grey[600],
                size: 30,
              ),
              onPressed: () async {
                await EngagementsCollection()
                    .toggleLike(userID: userId, eventID: widget.event.eventID);
                await _fetchEngagementData();
              },
            );
          },
        ),
        ValueListenableBuilder<int>(
          valueListenable: _likeCount,
          builder: (context, likeCount, child) {
            return Text(
              "$likeCount",
              style: TextStyle(
                color: Colors.grey[800],
                fontSize: 16,
                fontWeight: FontWeight.w600,
              ),
            );
          },
        ),
      ],
    );
  }

  Widget _buildDescriptionSection() {
    return Card(
      elevation: 6,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      child: Padding(
        padding: const EdgeInsets.all(20.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              "About this Event",
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.bold,
                color: Colors.black87,
              ),
            ),
            const SizedBox(height: 12),
            Text(
              widget.event.description,
              style: TextStyle(
                fontSize: 16,
                color: Colors.grey[800],
                height: 1.5,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildAdminSection() {
    return Card(
      elevation: 6,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      child: Padding(
        padding: const EdgeInsets.all(20.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              height: 8,
            ),
            if (!widget.event.happened) ...[
              Wrap(
                //mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  _buildActionButton(
                      "Registrations",
                      () => Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (context) =>
                                  RegisteredUsersPage(event: widget.event),
                            ),
                          )),
                  SizedBox(width: 8),
                  _buildActionButton(
                      "Tasks",
                      () => Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (context) => ManageTasksPage(
                                  clubId: widget.event.clubID,
                                  eventId: widget.event.eventID,
                                  isAdmin: widget.isAdmin,
                                  eventDate: widget.event.eventDate),
                            ),
                          )),
                  SizedBox(width: 8),
                  _buildActionButton("QR Code", _showQrCodeDialog),
                  SizedBox(width: 8),
                  _buildActionButton(
                      "Edit Event",
                      () => Navigator.pushReplacement(
                          context,
                          MaterialPageRoute(
                              builder: (context) => EventCreationPage(
                                  clubID: widget.event.clubID,
                                  event: widget
                                      .event))) /*.then(
                          (value) => {if (value == true) setState(() {})})*/
                      ),
                ],
              ),
            ] else ...[
              _buildRegisteredUsersSection(),
              const SizedBox(height: 8),
              _buildActionButton(
                "View Metrics",
                () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) => EventMetricsPage(event: widget.event),
                  ),
                ),
              )
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildActionButton(String label, VoidCallback onPressed) {
    return ElevatedButton(
      onPressed: onPressed,
      style: ElevatedButton.styleFrom(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        elevation: 4,
      ),
      child: Text(
        label,
        style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
      ),
    );
  }

  Widget _buildRegisteredUsersSection() {
    return FutureBuilder<int>(
      future: _getRegisteredUsersCount(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }
        final count = snapshot.data ?? 0;
        return OutlinedButton(
          onPressed: () => Navigator.push(
            context,
            MaterialPageRoute(
              builder: (context) => RegisteredUsersPage(event: widget.event),
            ),
          ),
          child: Text(
            "Registered Users: $count",
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w600,
              color: count > 0 ? Theme.of(context).primaryColor : Colors.grey,
            ),
          ),
        );
      },
    );
  }

  Widget _buildRegistrationButton() {
    return ValueListenableBuilder<bool>(
      valueListenable: isButtonDisabled,
      builder: (context, disabled, child) {
        return ElevatedButton(
          onPressed: disabled || isPast || isRegistered
              ? null
              : () async {
                  isButtonDisabled.value = true;

                  final success = await _handleRegistration();

                  if (success) {
                    // Update registration state and disable the button
                    isRegistered = true;
                    FirebaseAnalytics.instance.logEvent(
                        name: 'event_registration',
                        parameters: {'event': widget.event});
                  } else {
                    // Re-enable the button if registration failed
                    isButtonDisabled.value = false;
                  }
                },
          style: ElevatedButton.styleFrom(
            minimumSize: const Size(double.infinity, 56),
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            elevation: 6,
            backgroundColor: disabled || isPast || isRegistered
                ? Colors.grey[400]?.withValues(alpha: 0.8)
                : Theme.of(context).primaryColor,
          ),
          child: Text(
            isPast
                ? "Event Passed"
                : isRegistered
                    ? "Registered"
                    : "Register Now",
            style: const TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: Colors.white,
            ),
          ),
        );
      },
    );
  }

  Widget _buildScanQrCodeButton() {
    return Card(
      elevation: 6,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: ElevatedButton(
          onPressed: _scanQrCode,
          style: ElevatedButton.styleFrom(
            minimumSize: const Size(double.infinity, 56),
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            elevation: 4,
          ),
          child: const Text(
            "Scan QR Code for Attendance",
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
          ),
        ),
      ),
    );
  }

  Widget _buildFeedbackButton() {
    final TextEditingController commentController = TextEditingController();
    double rating = 3.0; // Default rating
    String organizationRating = 'Yes'; // Default dropdown value
    final eventCollection = EventCollection();

    return ElevatedButton(
      onPressed: () {
        showDialog(
          context: context,
          builder: (context) => AlertDialog(
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
            title: Text(
              'Feedback for ${widget.event.eventName}',
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
            content: StatefulBuilder(
              builder: (context, setState) => SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // Star Rating
                    const Text('Rate the event (1-5):'),
                    const SizedBox(height: 8),
                    RatingBar.builder(
                      initialRating: rating,
                      minRating: 1,
                      direction: Axis.horizontal,
                      allowHalfRating: false,
                      itemCount: 5,
                      itemSize: 30,
                      itemBuilder: (context, _) => const Icon(
                        Icons.star,
                        color: Colors.amber,
                      ),
                      onRatingUpdate: (value) {
                        setState(() {
                          rating = value;
                        });
                      },
                    ),
                    const SizedBox(height: 16),

                    // Organization Rating Dropdown
                    const Text('Was the event well-organized?'),
                    const SizedBox(height: 8),
                    DropdownButton<String>(
                      value: organizationRating,
                      items: ['Yes', 'Somewhat', 'No']
                          .map((value) => DropdownMenuItem(
                                value: value,
                                child: Text(value),
                              ))
                          .toList(),
                      onChanged: (value) {
                        setState(() {
                          organizationRating = value!;
                        });
                      },
                      isExpanded: true,
                      borderRadius: BorderRadius.circular(12),
                      underline: Container(
                        height: 2,
                        color: Colors.teal,
                      ),
                    ),
                    const SizedBox(height: 16),

                    // Comment Field
                    const Text('Additional Comments (optional):'),
                    const SizedBox(height: 8),
                    TextField(
                      controller: commentController,
                      maxLength: 200,
                      maxLines: 3,
                      decoration: InputDecoration(
                        hintText: 'Enter your feedback...',
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child:
                    const Text('Cancel', style: TextStyle(color: Colors.grey)),
              ),
              TextButton(
                onPressed: () async {
                  try {
                    if (userId.isEmpty) {
                      throw Exception('User not logged in');
                    }

                    await eventCollection.submitFeedback(
                      widget.event.eventID,
                      userId,
                      rating.toInt(),
                      organizationRating,
                      commentController.text.isEmpty
                          ? null
                          : commentController.text,
                    );

                    Navigator.pop(context); // Close dialog
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('Feedback submitted successfully!'),
                        backgroundColor: Colors.teal,
                      ),
                    );
                  } catch (e) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text('Failed to submit feedback: $e'),
                        backgroundColor: Colors.red,
                      ),
                    );
                  }
                },
                child:
                    const Text('Submit', style: TextStyle(color: Colors.teal)),
              ),
            ],
          ),
        );
      },
      style: ElevatedButton.styleFrom(
        minimumSize: const Size(double.infinity, 56),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        elevation: 6,
        backgroundColor: Colors.teal,
      ),
      child: const Text(
        "Give Feedback",
        style: TextStyle(
          fontSize: 18,
          fontWeight: FontWeight.bold,
          color: Colors.white,
        ),
      ),
    );
  }

  Widget _detailRow(IconData icon, String label, String value) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 26, color: Theme.of(context).primaryColor),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                  color: Theme.of(context).primaryColor,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                value,
                style: TextStyle(
                  fontSize: 14,
                  color: Colors.grey[800],
                ),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
      ],
    );
  }

  Future<bool> _handleRegistration() async {
    if (userId.isEmpty) {
      Fluttertoast.showToast(msg: 'User not logged in.');
      return false;
    }
    String userName = 'Unknown User';
    try {
      final userDoc = await FirebaseFirestore.instance
          .collection('users')
          .doc(userId)
          .get();
      userName = userDoc['username'] ?? 'Unknown User';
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
      } else {
        await EventCollection().registerUserToEvent(
          widget.event.eventID,
          userId,
          userName,
        );
        await StudentUsersCollection()
            .addEventToUserCalendar(userId, widget.event);
        FirebaseMessaging.instance.subscribeToTopic(widget.event.eventID);
        await _checkUserRegistrationStatus(); // Refresh registration status
        _fetchRegisteredUsersCount(); // Update count
        Fluttertoast.showToast(msg: 'Successfully Registered!');
        await FCMService().sendNotificationViaFCM(
            widget.event.postedBy,
            'new registration!',
            '$userName registered for event ${widget.event.eventName}!',
            {'type': 'event_update', 'eventId': widget.event.eventID});
      }
      return true;
    } catch (e) {
      Fluttertoast.showToast(msg: 'Failed to register: $e');
      return false;
    } finally {
      isButtonDisabled.value = false;
    }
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

  Future<String> _fetchPosterUsername() async {
    return await StudentUsersCollection().getUsername(widget.event.postedBy);
  }

  Future<void> _showQrCodeDialog() async {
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
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          title: Text(
            'QR Code for ${widget.event.eventName}',
            style: const TextStyle(fontWeight: FontWeight.bold),
          ),
          content: SizedBox(
            width: 300,
            height: 300,
            child: qrCode != null
                ? QrImageView(
                    data: qrCode,
                    version: QrVersions.auto,
                    size: 300.0,
                    backgroundColor: Colors.white,
                  )
                : const Center(child: Text('No QR code available')),
          ),
          actions: [
            TextButton(
              onPressed: () {
                _downloadQrCodeAsPdf(qrCode);
                Navigator.pop(context);
              },
              child: const Text('Download as PDF'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Close'),
            ),
          ],
        ),
      );
    } catch (e) {
      Fluttertoast.showToast(msg: 'Error fetching QR code: $e');
    }
  }

  Future<void> _downloadQrCodeAsPdf(String? qrCode) async {
    if (qrCode == null) {
      Fluttertoast.showToast(msg: 'No QR code available');
      return;
    }
    final pdf = pw.Document();
    pdf.addPage(
      pw.Page(
        build: (pw.Context context) => pw.Center(
          child: pw.BarcodeWidget(
            data: qrCode,
            barcode: pw.Barcode.qrCode(),
            width: 100,
            height: 100,
          ),
        ),
      ),
    );
    final directory = await getExternalStorageDirectory();
    final filePath =
        '${directory!.path}/Downloads/${widget.event.eventID}_qr.pdf';
    final file = File(filePath);
    await file.writeAsBytes(await pdf.save());
    Fluttertoast.showToast(msg: 'QR Code saved to: $filePath');
  }

  void _scanQrCode() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => QrScannerScreen(
          eventId: widget.event.eventID,
          onAttendanceMarked: () {
            Fluttertoast.showToast(msg: 'Attendance marked!');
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

  const RegistrationFormDialog({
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
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      title: const Text(
        'Registration Form',
        style: TextStyle(fontWeight: FontWeight.bold),
      ),
      content: Form(
        key: _formKey,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: widget.registrationForm.map((field) {
              return Padding(
                padding: const EdgeInsets.symmetric(vertical: 10.0),
                child: _buildFormField(field),
              );
            }).toList(),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel', style: TextStyle(color: Colors.grey)),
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
              Fluttertoast.showToast(msg: 'Registration request submitted!');
              Navigator.pop(context);
            }
          },
          style: ElevatedButton.styleFrom(
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          ),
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
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 8),
            TextFormField(
              decoration: InputDecoration(
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                filled: true,
                fillColor: Colors.grey[100],
              ),
              validator: (value) =>
                  value == null || value.isEmpty ? 'Required' : null,
              onSaved: (value) => _answers[field['question']] = value,
            ),
          ],
        );
      case 'checkbox':
        return CheckboxListTile(
          title: Text(field['question'], style: const TextStyle(fontSize: 16)),
          value: _answers[field['question']] ?? false,
          onChanged: (value) =>
              setState(() => _answers[field['question']] = value ?? false),
          activeColor: Theme.of(context).primaryColor,
        );
      default:
        return const SizedBox.shrink();
    }
  }
}

extension CompareDateOnly on DateTime {
  bool isSameDay(DateTime other) =>
      year == other.year && month == other.month && day == other.day;
}
