import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:fluttertoast/fluttertoast.dart';
import 'package:intl/intl.dart';
import 'package:uni_hub/components/chat.dart';
import 'package:uni_hub/components/club.dart';
import 'package:uni_hub/components/event.dart';
import 'package:uni_hub/components/user.dart';
import 'package:uni_hub/pages/events/engagement.dart';
import 'package:uni_hub/pages/events/event_creation_page.dart';
import 'package:uni_hub/pages/events/registered_users_page.dart';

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
  final TextEditingController _recipientController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _initializePage();
    isPast = widget.event.eventDate.toDate().isBefore(DateTime.now());
  }

  Future<void> _initializePage() async {
    await _fetchRegisteredUsersCount();
    await _checkUserRegistrationStatus();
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
      appBar: AppBar(
        title: const Text('Event Details'),
        leading: null, // Removes the back button
      ),
      body: CustomScrollView(
        slivers: [
          SliverAppBar(
            expandedHeight: 200.0,
            leading: null,
            flexibleSpace: FlexibleSpaceBar(
              background: widget.event.eventImgUrl.isNotEmpty
                  ? Image.network(
                      widget.event.eventImgUrl,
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
                      'assets/pink_circle.png',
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
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const SizedBox(height: 16),
                      Text(
                        'Event: ${widget.event.eventName}',
                        style: const TextStyle(
                          fontSize: 28,
                          fontWeight: FontWeight.bold,
                        ),
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 26),
                      if (widget.isAdmin)
                        // Registered Users Section
                        _buildRegisteredUsersSection(),

                      // Event Details Card
                      Card(
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                        elevation: 3,
                        child: Padding(
                          padding: const EdgeInsets.all(16.0),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              _detailRow(
                                  Icons.calendar_today, "Date", formattedDate),
                              Divider(
                                height: 32,
                                color: Theme.of(context).colorScheme.surface,
                              ),
                              _detailRow(
                                  Icons.access_time, "Time", formattedTime),
                              Divider(
                                height: 32,
                                color: Theme.of(context).colorScheme.surface,
                              ),
                              _detailRow(Icons.category, "Type",
                                  widget.event.eventType),
                              Divider(
                                height: 32,
                                color: Theme.of(context).colorScheme.surface,
                              ),
                              _detailRow(Icons.location_on, "Location",
                                  widget.event.location),
                              Divider(
                                height: 32,
                                color: Theme.of(context).colorScheme.surface,
                              ),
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
                      ),
                      const SizedBox(height: 10),

                      // Like and Share Options
                      Row(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          // Like Button with Engagement Handling
                          FutureBuilder<bool>(
                            future: EngagementsCollection().isLikedByUser(
                              eventID: widget.event.eventID,
                              userID: userId,
                            ),
                            builder: (context, snapshot) {
                              if (snapshot.connectionState ==
                                  ConnectionState.waiting) {
                                return Icon(Icons.favorite_border,
                                    color: Colors.grey);
                              }

                              bool isLiked = snapshot.data ?? false;

                              return Row(
                                children: [
                                  IconButton(
                                    icon: Icon(
                                      isLiked
                                          ? Icons.favorite
                                          : Icons.favorite_border,
                                      color:
                                          isLiked ? Colors.pink : Colors.grey,
                                    ),
                                    onPressed: () async {
                                      await EngagementsCollection().toggleLike(
                                        eventID: widget.event.eventID,
                                        userID: userId,
                                      );
                                      setState(
                                          () {}); // Rebuild UI to reflect changes
                                    },
                                  ),
                                  FutureBuilder<int>(
                                    future: EngagementsCollection()
                                        .countEngagementsByType(
                                      eventID: widget.event.eventID,
                                      engagementType: 'like',
                                    ),
                                    builder: (context, snapshot) {
                                      if (snapshot.connectionState ==
                                          ConnectionState.waiting) {
                                        return Text("...");
                                      }
                                      int likesCount = snapshot.data ?? 0;
                                      return Text("$likesCount");
                                    },
                                  ),
                                ],
                              );
                            },
                          ),

                          // Share Button
                          IconButton(
                            icon: Icon(Icons.share,
                                color: Theme.of(context).colorScheme.primary),
                            onPressed: () {
                              _showShareDialog(context);
                            },
                          ),
                        ],
                      ),

                      // Registration Button
                      ElevatedButton(
                        onPressed: isButtonDisabled || isPast
                            ? null
                            : () async {
                                await _handleRegistration();
                              },
                        child: Text("Register Now"),
                      ),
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

  Future<void> _sendEventMessage(String recipientId, String eventUrl) async {
    try {
      final String message =
          "Check out this event: ${widget.event.eventName} happening at ${widget.event.location}. Join now! $eventUrl";

      // Send the event message to the chat collection
      final snapshots =
          await ChatCollection().chatCollection.where('participants', whereIn: {
        [userId, recipientId],
        [recipientId, userId]
      }).get();

      final doc = snapshots.docs.first.reference.collection('messages').doc();
      await doc.set({
        //  'receiverId': recipientId,
        'senderId': userId,
        'text': message,
        'timestamp': FieldValue.serverTimestamp(),
      });
      // Optional: Trigger a notification to the recipient
      // _sendEventNotification(recipientId, message);

      // Show a toast indicating success
      Fluttertoast.showToast(
        msg: 'Event shared successfully!',
        toastLength: Toast.LENGTH_LONG,
      );
    } catch (e) {
      Fluttertoast.showToast(
        msg: 'Error sharing event: $e',
        toastLength: Toast.LENGTH_LONG,
      );
    }
  }

  String generateEventUrl(String eventId) {
    return 'https://unihub.com/events/$eventId';
  }

  void _showShareDialog(BuildContext context) {
    final TextEditingController recipientController = TextEditingController();

    showModalBottomSheet(
      context: context,
      builder: (context) {
        return Padding(
          padding: const EdgeInsets.all(16.0),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: recipientController,
                decoration: const InputDecoration(
                  labelText: 'Enter Recipient name',
                ),
              ),
              const SizedBox(height: 20),
              ElevatedButton(
                onPressed: () async {
                  final recipientName = recipientController.text.trim();
                  final recipientId = await StudentUsersCollection()
                      .usersCollection
                      .where('username', isEqualTo: recipientName)
                      .get();

                  if (recipientId.docs.isNotEmpty) {
                    final eventUrl = generateEventUrl(widget.event.eventID);
                    await _sendEventMessage(
                        recipientId.docs.first.id, eventUrl);
                  }
                  Navigator.pop(context); // Close the bottom sheet
                },
                child: const Text('Send Event'),
              ),
            ],
          ),
        );
      },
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

  Future<bool> _checkIfUserIsClubAdmin() async {
    try {
      final event = widget.event;
      final clubID = event.clubID;

      // Fetch clubMembers subcollection
      final clubMembersSnapshot = await FirebaseFirestore.instance
          .collection('clubs')
          .doc(clubID)
          .collection('clubMembers')
          .where('role', isEqualTo: 'admin')
          .get();

      final currentUserID = FirebaseAuth.instance.currentUser?.uid;

      // Check if the current user is the admin
      for (var doc in clubMembersSnapshot.docs) {
        if (doc.id == currentUserID) {
          return true;
        }
      }

      return false;
    } catch (e) {
      print("Error checking admin status: $e");
      return false;
    }
  }

  Future<String> _fetchPosterUsername() async {
    return await StudentUsersCollection().getUsername(widget.event.postedBy);
  }

  Future<String> _fetchClubName() async {
    return await ClubsCollection().getClubName(widget.event.clubID);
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
                  ? () => Navigator.push(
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
                      ? Theme.of(context).colorScheme.primary
                      : Theme.of(context).disabledColor,
                ),
              ),
            ),
            IconButton(
              onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                      builder: (context) => ManageTasksPage(
                            clubId: widget.event.clubID,
                            eventId: widget.event.eventID,
                            isAdmin: widget.isAdmin, // extra
                          ))),
              icon: Icon(Icons.checklist),
              tooltip: "manage tasks",
            ),
            IconButton(
                onPressed: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                        builder: (context) =>
                            EventCreationPage(clubID: widget.event.clubID))),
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
        Icon(icon, size: 26),
        const SizedBox(width: 12),
        Expanded(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: Colors.grey,
                ),
              ),
              const SizedBox(width: 20),
              Text(
                value,
                style: const TextStyle(fontSize: 16),
              ),
            ],
          ),
        ),
      ],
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

              // Submit the registration request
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

  // Helper function to build different types of form fields based on the registration form data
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
            SizedBox(
                height:
                    8), // Add some space between the question and the text field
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

      // case 'dropdown':
      //   return DropdownButtonFormField<String>(
      //     decoration: InputDecoration(
      //       labelText: field['question'],
      //       border: OutlineInputBorder(),
      //     ),
      //     items: (field['options'] as List<String>).map((option) {
      //       return DropdownMenuItem<String>(
      //         value: option,
      //         child: Text(option),
      //       );
      //     }).toList(),
      //     validator: (value) {
      //       if (value == null || value.isEmpty) {
      //         return 'Please select an option';
      //       }
      //       return null;
      //     },
      //     onSaved: (value) {
      //       _answers[field['question']] = value;
      //     },
      //   );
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
