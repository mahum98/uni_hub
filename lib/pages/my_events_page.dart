import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:uni_hub/events/event.dart';
import 'package:uni_hub/events/event_page.dart';
import 'package:uni_hub/themes/custom_scaffold.dart';

class MyEventsPage extends StatelessWidget {
  final String userID;

  MyEventsPage({required this.userID});

  // Fetch and categorize events into upcoming and past
  Future<Map<String, List<Event>>> getDividedEvents(String userID) async {
    try {
      QuerySnapshot snapshot = await FirebaseFirestore.instance
          .collection('users')
          .doc(userID)
          .collection('registeredEvents')
          .get();

      List<Event> upcomingEvents = [];
      List<Event> pastEvents = [];

      for (var doc in snapshot.docs) {
        String eventID = doc.id;
        Event? event = await EventCollection().getEventById(eventID);

        if (event != null) {
          DateTime eventDate = event.eventDate.toDate();

          // Determine if the event is upcoming or past
          if (event.isAllDay) {
            // All-day event
            if (eventDate.isAfter(DateTime.now())) {
              upcomingEvents.add(event);
            } else {
              pastEvents.add(event);
            }
          } else if (event.startTime != null && event.endTime != null) {
            // Events with specific start and end times
            DateTime startTime = event.startTime!.toDate();
            if (startTime.isAfter(DateTime.now())) {
              upcomingEvents.add(event);
            } else {
              pastEvents.add(event);
            }
          } else {
            // Event has no specific timing
            if (eventDate.isAfter(DateTime.now())) {
              upcomingEvents.add(event);
            } else {
              pastEvents.add(event);
            }
          }
        }
      }

      return {'upcoming': upcomingEvents, 'past': pastEvents};
    } catch (e) {
      print("Error categorizing events: $e");
      return {'upcoming': [], 'past': []};
    }
  }

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2, // Two tabs: Upcoming and Past
      child: CustomScaffold(
        appBar: AppBar(
          title: const Text('My Events'),
          bottom: const TabBar(
            tabs: [
              Tab(text: 'Upcoming Events'),
              Tab(text: 'Past Events'),
            ],
          ),
        ),
        body: FutureBuilder<Map<String, List<Event>>>(
          future: getDividedEvents(userID),
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const Center(child: CircularProgressIndicator());
            }

            if (snapshot.hasError) {
              return Center(child: Text('Error: ${snapshot.error}'));
            }

            if (!snapshot.hasData) {
              return const Center(child: Text('No events found.'));
            }

            List<Event> upcomingEvents = snapshot.data!['upcoming']!;
            List<Event> pastEvents = snapshot.data!['past']!;

            return TabBarView(
              children: [
                // Upcoming Events Tab
                buildEventList(context, upcomingEvents, 'No upcoming events found.'),
                // Past Events Tab
                buildEventList(context, pastEvents, 'No past events found.'),
              ],
            );
          },
        ),
      ),
    );
  }

  // Helper method to build the event list for a tab
  Widget buildEventList(BuildContext context, List<Event> events, String emptyMessage) {
    if (events.isEmpty) {
      return Center(child: Text(emptyMessage));
    }

    return ListView.builder(
      itemCount: events.length,
      itemBuilder: (context, index) {
        Event event = events[index];

        String eventTimeDisplay;
        if (event.isAllDay) {
          eventTimeDisplay = "All Day";
        } else if (event.startTime != null && event.endTime != null) {
          eventTimeDisplay =
          "${TimeOfDay.fromDateTime(event.startTime!.toDate()).format(context)} - "
              "${TimeOfDay.fromDateTime(event.endTime!.toDate()).format(context)}";
        } else {
          eventTimeDisplay = "No Specific Time";
        }

        return Card(
          margin: const EdgeInsets.all(8.0),
          elevation: 5.0,
          child: ListTile(
            title: Text(event.eventName),
            subtitle: Text(
              "Date: ${event.eventDate.toDate().toLocal().toString().split(' ')[0]} • $eventTimeDisplay",
            ),
            trailing: const Icon(Icons.arrow_forward),
            onTap: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => EventPage(event: event),
                ),
              );
            },
          ),
        );
      },
    );
  }
}
