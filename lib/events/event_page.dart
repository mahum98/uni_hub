import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:uni_hub/components/user.dart';
import 'package:uni_hub/events/event.dart';
import 'package:uni_hub/themes/custom_scaffold.dart';
import 'package:uni_hub/themes/searched_scaffold.dart';

class EventPage extends StatefulWidget {
  final Event event;

  const EventPage({Key? key, required this.event}) : super(key: key);

  @override
  State<EventPage> createState() => _EventPageState();
}

class _EventPageState extends State<EventPage> {
  // Function to fetch username based on userId
  Future<String> _fetchPosterUsername() async {
    return await StudentUsersCollection().getUsername(widget.event.postedBy);
  }

  @override
  Widget build(BuildContext context) {
    // Convert Timestamps to DateTime
    DateTime eventDateTime = widget.event.eventDate.toDate();
    String formattedDate = DateFormat('MMMM dd, yyyy').format(eventDateTime);
    String formattedTime = DateFormat('h:mm a').format(eventDateTime);

    return SearchedScaffold(
      appBar: AppBar(
        title: const Text('Event Details'),
      ),
      body: Stack(
        children: [
          // Main Scrollable Content
          Padding(
            padding: const EdgeInsets.all(16.0),
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const SizedBox(height: 16),
                  // Event Name
                  Text(
                    'Event: ${widget.event.eventName}',
                    style: const TextStyle(
                      fontSize: 28,
                      fontWeight: FontWeight.bold,
                    ),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 26),
                  // Event Details in a Card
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
                            color: Theme
                                .of(context)
                                .colorScheme
                                .surface,
                          ),
                          _detailRow(Icons.access_time, "Time", formattedTime),
                          Divider(
                            height: 32,
                            color: Theme
                                .of(context)
                                .colorScheme
                                .surface,
                          ),
                          _detailRow(Icons.category, "Type", widget.event
                              .eventType),
                          Divider(
                            height: 32,
                            color: Theme
                                .of(context)
                                .colorScheme
                                .surface,
                          ),
                          _detailRow(Icons.location_on, "Location", widget.event
                              .location),
                          Divider(
                            height: 32,
                            color: Theme
                                .of(context)
                                .colorScheme
                                .surface,
                          ),
                          _detailRow(
                            Icons.public,
                            "Public Event",
                            widget.event.isPublic ? "Yes" : "No",
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  // Event Description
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
                          const Text(
                            "Description",
                            style: TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            widget.event.description,
                            style: const TextStyle(fontSize: 16),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  // Posted By
                  Card(
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    elevation: 3,
                    child: Padding(
                      padding: const EdgeInsets.all(16.0),
                      child: Row(
                        children: [
                          const Icon(Icons.person, size: 26),
                          const SizedBox(width: 8),
                          FutureBuilder<String>(
                            future: _fetchPosterUsername(),
                            // Fetch username asynchronously
                            builder: (context, snapshot) {
                              if (snapshot.connectionState ==
                                  ConnectionState.waiting) {
                                return const Text(
                                  'Loading...',
                                  style: TextStyle(fontSize: 16),
                                );
                              } else if (snapshot.hasError) {
                                return const Text(
                                  'Error fetching user',
                                  style: TextStyle(fontSize: 16),
                                );
                              } else if (snapshot.hasData) {
                                return Text(
                                  'Posted by: ${snapshot.data}',
                                  style: const TextStyle(fontSize: 16),
                                );
                              } else {
                                return const Text(
                                  'Posted by: Unknown',
                                  style: TextStyle(fontSize: 16),
                                );
                              }
                            },
                          ),

                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 60,)
                ],
              ),
            ),
          ),
          // Floating Action Button
          Positioned(
            bottom: 20,
            left: 0,
            right: 0,
            child: Center(
            child: FloatingActionButton.extended(

              onPressed: () {
                // Handle the "Register Now" action
                print('Register Now button clicked!');
              },
              label: const Text(
                'Register Now',
                style: TextStyle(fontWeight: FontWeight.bold),

              ),
    icon: const Icon(Icons.event_available),
    backgroundColor: Theme.of(context).primaryColor,
    shape: RoundedRectangleBorder(
    borderRadius: BorderRadius.circular(30), // More rounded edges
    ),
          ),
          ),
          ),
        ],
      ),
    );
  }

// Helper function for a detail row
  Widget _detailRow(IconData icon, String label, String value) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 26,),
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
                style: const TextStyle(
                  fontSize: 16,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}