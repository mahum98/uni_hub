import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:uni_hub/components/club.dart';
import 'package:uni_hub/components/event.dart';
import 'package:uni_hub/components/user.dart';
import 'package:uni_hub/pages/events/registered_users_page.dart';

class EventPage extends StatefulWidget {
  final Event event;

  const EventPage({Key? key, required this.event}) : super(key: key);

  @override
  State<EventPage> createState() => _EventPageState();
}

class _EventPageState extends State<EventPage> {
  late Future<bool> isClubAdminFuture;
  List<Map<String, dynamic>> _events = [];
  final String userId = FirebaseAuth.instance.currentUser?.uid ?? '';
  bool isButtonDisabled = false;

  @override
  void initState() {
    super.initState();
    isClubAdminFuture = _checkIfUserIsClubAdmin();
    _checkUserRegistrationStatus();
  }

  Future<void> _checkUserRegistrationStatus() async {
    try {
      bool alreadyRegisteredOrRequested =
      await EventCollection().isUserAlreadyRegisteredOrRequested(
        userId!,
        widget.event,
      );

      setState(() {
        isButtonDisabled = alreadyRegisteredOrRequested;
      });
    } catch (e) {
      // Handle any errors gracefully
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("Error checking registration status: $e")),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    DateTime eventDateTime = widget.event.eventDate.toDate();
    String formattedDate = DateFormat('MMMM dd, yyyy').format(eventDateTime);
    String formattedTime; // Declare formattedTime outside of the if-else block

    if (widget.event.isAllDay) {
      formattedTime = "All Day";
    } else {
      formattedTime = DateFormat('h:mm a').format(eventDateTime);
    }

    return Scaffold(
        appBar: AppBar(
          title: const Text('Event Details'),
          leading: null,  // Removes the back button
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
                  'assets/pink_circle.png', // Fallback image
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
                        _buildRegisteredUsersSection(),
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
                                _detailRow(Icons.calendar_today, "Date", formattedDate),
                                Divider(
                                  height: 32,
                                  color: Theme.of(context).colorScheme.surface,
                                ),
                                _detailRow(Icons.access_time, "Time", formattedTime),
                                Divider(
                                  height: 32,
                                  color: Theme.of(context).colorScheme.surface,
                                ),
                                _detailRow(Icons.category, "Type", widget.event.eventType),
                                Divider(
                                  height: 32,
                                  color: Theme.of(context).colorScheme.surface,
                                ),
                                _detailRow(Icons.location_on, "Location", widget.event.location),
                                Divider(
                                  height: 32,
                                  color: Theme.of(context).colorScheme.surface,
                                ),
                                _detailRow(
                                  Icons.public,
                                  "Who can attend?",
                                  widget.event.isPublic ? "Everyone" : "Club members only",
                                ),
                                if (widget.event.link != null && widget.event.link!.isNotEmpty) ...[
                                  Divider(
                                    height: 32,
                                    color: Theme.of(context).colorScheme.surface,
                                  ),
                                  _detailRow(Icons.attachment, "Link", widget.event.link!),
                                ],
                              ],

                            ),
                          ),
                        ),
                        const SizedBox(height: 8),
                        Card(
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                            elevation: 3,
                            child: Padding(
                              padding: const EdgeInsets.all(16.0),
                              child: Column(
                                children: [
                                  Row(
                                      children: [
                                        const Icon(Icons.groups, size: 26),
                                        const SizedBox(width: 8),
                                        FutureBuilder<String>(
                                          future: _fetchClubName(),
                                          builder: (context, snapshot) {
                                            if (snapshot.connectionState == ConnectionState.waiting) {
                                              return const Text('Loading...', style: TextStyle(fontSize: 16));
                                            } else if (snapshot.hasError) {
                                              return const Text('Error fetching user', style: TextStyle(fontSize: 16));
                                            } else if (snapshot.hasData) {
                                              return Text(
                                                '${snapshot.data}',
                                                style: const TextStyle(fontSize: 16),
                                              );
                                            } else {
                                              return const Text('Unknown Club', style: TextStyle(fontSize: 16));
                                            }
                                          },
                                        ),]
                                  ),
                                  const SizedBox(height: 5),
                                  Row(
                                    children: [

                                      const SizedBox(width: 1),

                                      FutureBuilder<String>(
                                        future: _fetchPosterUsername(),
                                        builder: (context, snapshot) {
                                          if (snapshot.connectionState == ConnectionState.waiting) {
                                            return const Text('Loading...', style: TextStyle(fontSize: 16));
                                          } else if (snapshot.hasError) {
                                            return const Text('Error fetching user', style: TextStyle(fontSize: 16));
                                          } else if (snapshot.hasData) {
                                            return Text(
                                              'Posted by: ${snapshot.data}',
                                              style: const TextStyle(fontSize: 16),
                                            );
                                          } else {
                                            return const Text('Posted by: Unknown', style: TextStyle(fontSize: 16));
                                          }
                                        },
                                      ),
                                    ],
                                  ),


                                ],
                              ),
                            )
                        ),const SizedBox(height: 10),
                        Positioned(
                          bottom: 20,
                          left: 0,
                          right: 0,
                          child: Center(
                            child: ElevatedButton(
                              onPressed: isButtonDisabled
                                  ? null // Disable button if the user has already registered or requested
                                  : () async {
                                if (userId!.isEmpty) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    const SnackBar(content: Text('User not logged in!')),
                                  );
                                  return;
                                }

                                String userName = 'Unknown User';
                                try {
                                  final userDoc = await FirebaseFirestore.instance
                                      .collection('users')
                                      .doc(userId)
                                      .get();
                                  userName = userDoc['username'] ?? 'Unknown User';
                                } catch (e) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(content: Text('Failed to fetch user details: $e')),
                                  );
                                  return;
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
                                      userId!,
                                      userName,
                                    );
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      const SnackBar(content: Text('Successfully registered!')),
                                    );
                                  }
                                } catch (e) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(content: Text('Failed to register: $e')),
                                  );
                                }
                              },
                              child: Text(isButtonDisabled
                                  ? "Already Registered or Requested"
                                  : "Register Now"),
                            ),
                          ),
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

  Future<bool> _checkIfUserIsClubAdmin() async {
    try {
      final event = widget.event;
      final clubID = event.clubID; // Ensure the `clubID` exists in `event`
      if (clubID == null) {
        return false;
      }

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

  // Future<void> registerToEvent(String eventID) async {
  //   final String userID = FirebaseAuth.instance.currentUser!.uid;
  //
  //   try {
  //     // Fetch current user's data (e.g., username)
  //     final userDoc = await FirebaseFirestore.instance.collection('users').doc(userID).get();
  //     final String userName = userDoc['username'] ?? 'Unknown User';
  //
  //     // Fetch event data (now including 'eventDateTime' and 'happened' field)
  //     final eventDoc = await FirebaseFirestore.instance.collection('events').doc(eventID).get();
  //     final eventData = eventDoc.data() as Map<String, dynamic>;
  //
  //     if (eventData == null) {
  //       throw Exception("Event data not found");
  //     }
  //
  //     // Register user to the event using EventCollection
  //     final eventCollection = EventCollection();
  //     await eventCollection.registerUserToEvent(eventID, userID, userName, eventData);
  //
  //     // Register user to the event in their "registeredEvents" subcollection using StudentUsersCollection
  //     final studentUsersCollection = StudentUsersCollection();
  //
  //     // Store the event registration in the "registeredEvents" subcollection
  //     await studentUsersCollection.registerUserToEvent(eventID, userID, eventData);
  //
  //     ScaffoldMessenger.of(context).showSnackBar(
  //       const SnackBar(content: Text('Registered successfully!')),
  //     );
  //   } catch (e) {
  //     ScaffoldMessenger.of(context).showSnackBar(
  //       SnackBar(content: Text('Failed to register: $e')),
  //     );
  //   }
  // }

  Widget _buildRegisteredUsersSection() {
    return FutureBuilder<bool>(
      future: isClubAdminFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const CircularProgressIndicator();
        }
        if (snapshot.hasError) {
          return Text("Error: ${snapshot.error}");
        }
        if (snapshot.data == true) {
          return FutureBuilder<int>(
            future: _getRegisteredUsersCount(),
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) {
                return const CircularProgressIndicator();
              }
              if (snapshot.hasError) {
                return Text("Error: ${snapshot.error}");
              }

              final count = snapshot.data ?? 0;
              return TextButton(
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
              );
            },
          );
        }
        return const SizedBox.shrink();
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

              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('Request sent for approval!')),
              );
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
