// lib/screens/event_page_loader.dart
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:uni_hub/components/club.dart'; // Adjust import if needed
import 'package:uni_hub/components/event.dart';
import 'package:uni_hub/pages/events/event_page.dart';

class EventPageLoader extends StatelessWidget {
  final String eventId;
  final EventCollection _eventCollection = EventCollection();
  final ClubsCollection _clubCollection =
      ClubsCollection(); // Adjust class name if different

  EventPageLoader({required this.eventId});

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<Event?>(
      future: _eventCollection.getEventById(eventId),
      builder: (context, eventSnapshot) {
        if (eventSnapshot.connectionState == ConnectionState.waiting) {
          return Scaffold(body: Center(child: CircularProgressIndicator()));
        }
        if (!eventSnapshot.hasData || eventSnapshot.data == null) {
          return Scaffold(body: Center(child: Text('Event not found')));
        }

        final event = eventSnapshot.data!;
        final user = FirebaseAuth.instance.currentUser;

        return FutureBuilder<String?>(
          future: user != null
              ? _clubCollection.getUserRoleInClub(event.clubID, user.uid)
              : Future.value(null),
          builder: (context, roleSnapshot) {
            if (roleSnapshot.connectionState == ConnectionState.waiting) {
              return Scaffold(body: Center(child: CircularProgressIndicator()));
            }

            final isAdmin = roleSnapshot.data ==
                'admin'; // Adjust 'admin' to your role string
            print('event page loader: $isAdmin');
            return EventPage(event: event, isAdmin: isAdmin);
          },
        );
      },
    );
  }
}
