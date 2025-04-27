import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:uni_hub/components/event.dart';
import 'package:uni_hub/pages/events/event_page.dart';
import 'package:uni_hub/themes/custom_scaffold.dart';

class MyEventsPage extends StatelessWidget {
  final String userID;

  MyEventsPage({required this.userID});

  Future<Map<String, List<Event>>> getDividedEvents(String userID) async {
    try {
      // Fetch all events
      QuerySnapshot snapshot =
          await FirebaseFirestore.instance.collection('events').get();

      // Initialize lists for categorized events
      List<Event> upcomingEvents = [];
      List<Event> pastEvents = [];

      // Process each event to check if the user is registered
      for (var doc in snapshot.docs) {
        String eventID = doc.id;

        // Check if the user exists in the 'registeredUsers' subcollection of this event
        DocumentSnapshot registeredUserDoc = await FirebaseFirestore.instance
            .collection('events')
            .doc(eventID)
            .collection('registeredUsers')
            .doc(userID)
            .get();

        if (registeredUserDoc.exists) {
          // User is registered for this event; fetch event details
          Event? event = await EventCollection().getEventById(eventID);

          if (event != null) {
            // Categorize the event based on the 'happened' attribute
            if (event.happened) {
              pastEvents.add(event);
            } else {
              upcomingEvents.add(event);
            }
          }
        }
      }

      // Return categorized events
      return {'upcoming': upcomingEvents, 'past': pastEvents};
    } catch (e) {
      // Handle errors and return empty lists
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
          bottom: TabBar(
            splashBorderRadius: BorderRadius.circular(10),
            indicatorSize: TabBarIndicatorSize.tab,
            labelColor: Colors.white60,
            unselectedLabelColor: Colors.black38,
            indicator: BoxDecoration(
                color: Theme.of(context).primaryColor,
                borderRadius: BorderRadius.only(
                    topLeft: Radius.circular(10),
                    topRight: Radius.circular(10))),
            tabs: const [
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
                buildEventList(
                    context, upcomingEvents, 'No upcoming events found.'),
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
  Widget buildEventList(
      BuildContext context, List<Event> events, String emptyMessage) {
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
        } else {
          final startTime = TimeOfDay.fromDateTime(event.eventDate.toDate());
          final endTime = TimeOfDay.fromDateTime(event.endDate.toDate());
          eventTimeDisplay =
              "${startTime.format(context)} - ${endTime.format(context)}";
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
              print('my events page' + event.postedBy == userID);
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => EventPage(
                    event: event,
                    isAdmin: event.postedBy.compareTo(userID) == 0,
                  ),
                ),
              );
            },
          ),
        );
      },
    );
  }
}
