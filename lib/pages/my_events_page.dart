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
          String? timeFrame = event.eventTimeFrame;

          // Determine if the event is upcoming or past
          if (eventDate.isAfter(DateTime.now())) {
            upcomingEvents.add(event);
          } else if (eventDate.isAtSameMomentAs(DateTime.now())) {
            // Event is today, check time frame
            if (_isTimeFrameInFuture(eventDate, timeFrame)) {
              upcomingEvents.add(event);
            } else {
              pastEvents.add(event);
            }
          } else {
            pastEvents.add(event);
          }
        }
      }

      return {'upcoming': upcomingEvents, 'past': pastEvents};
    } catch (e) {
      print("Error categorizing events: $e");
      return {'upcoming': [], 'past': []};
    }
  }

  // Helper to check if the event's time frame is in the future
  bool _isTimeFrameInFuture(DateTime eventDate, String? timeFrame) {
    try {
      DateTime now = DateTime.now();

      // Check if it's an all-day event
      if (timeFrame == null || timeFrame.isEmpty) {
        return eventDate.isAtSameMomentAs(DateTime(now.year, now.month, now.day)) ||
            eventDate.isAfter(now);
      }

      // Parse time frame: e.g., "14:00-16:00"
      List<String> times = timeFrame.split('-');
      if (times.length != 2) return false;

      // Convert time frame to DateTime
      DateTime startTime = DateTime(
        eventDate.year,
        eventDate.month,
        eventDate.day,
        int.parse(times[0].split(':')[0]), // Start hour
        int.parse(times[0].split(':')[1]), // Start minute
      );
      DateTime endTime = DateTime(
        eventDate.year,
        eventDate.month,
        eventDate.day,
        int.parse(times[1].split(':')[0]), // End hour
        int.parse(times[1].split(':')[1]), // End minute
      );

      // Check if the current time is before the end time
      return now.isBefore(endTime);
    } catch (e) {
      print("Error parsing time frame: $e");
      return false;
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

        return Card(
          margin: const EdgeInsets.all(8.0),
          elevation: 5.0,
          child: ListTile(
            title: Text(event.eventName),
            subtitle: Text(
              event.eventTimeFrame == null || event.eventTimeFrame!.isEmpty
                  ? 'All-day event on ${event.eventDate.toDate()}'
                  : 'Date: ${event.eventDate.toDate()}, Time: ${event.eventTimeFrame}',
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
