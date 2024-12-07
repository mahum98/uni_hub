import 'package:flutter/material.dart';
import 'package:fluttertoast/fluttertoast.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:uni_hub/clubs/club.dart';
import 'package:uni_hub/components/user.dart';
import 'package:uni_hub/events/event.dart';
import 'package:uni_hub/events/event_page.dart';
import 'package:uni_hub/pages/calendar_page.dart';
import 'package:uni_hub/pages/profile_page.dart';
import 'package:uni_hub/pages/search_page.dart';
import '../authentication/login_page.dart';
import '../services/auth_service.dart';
import '../themes/custom_scaffold.dart';
import 'notifications_page.dart';

class FeedPage extends StatefulWidget {
  const FeedPage({super.key});

  @override
  State<FeedPage> createState() => _FeedPageState();
}

class _FeedPageState extends State<FeedPage> {
  String? userId;
  List<Event> events = [];
  bool isLoading = true;
  String sortOrder = "Latest First"; // Default sorting order

  @override
  void initState() {
    super.initState();
    _getUserId();
    _fetchEvents();
  }

  // Fetch the current user's ID from Firebase Auth
  void _getUserId() {
    final user = FirebaseAuth.instance.currentUser;
    if (user != null) {
      setState(() {
        userId = user.uid;
      });
    }
  }
  Future<void> _fetchEvents() async {
    try {
      print("Fetching events from Firestore...");
      QuerySnapshot querySnapshot =
      await FirebaseFirestore.instance.collection('events').get();

      print("Fetched ${querySnapshot.docs.length} documents.");

      if (querySnapshot.docs.isNotEmpty) {
        List<Event> fetchedEvents = querySnapshot.docs.map((doc) {
          try {
            print("Mapping document ID: ${doc.id}, Data: ${doc.data()}");
            return Event.fromFirestore(doc);
          } catch (e) {
            print("Error mapping document ID: ${doc.id}: $e");
            return null; // Skip the problematic document
          }
        }).whereType<Event>().toList();

        print("Successfully mapped ${fetchedEvents.length} events.");

        // Sort events based on the selected order
        if (sortOrder == "Latest First") {
          fetchedEvents.sort((a, b) => b.postedAt.compareTo(a.postedAt));
        } else {
          fetchedEvents.sort((a, b) => a.postedAt.compareTo(b.postedAt));
        }

        setState(() {
          events = fetchedEvents;
          isLoading = false;
        });
      } else {
        print("No documents found in Firestore.");
        setState(() {
          isLoading = false;
          events = [];
        });
      }
    } catch (e) {
      print("Error fetching events: ${e.runtimeType}: ${e.toString()}");
      setState(() {
        isLoading = false;
        events = [];
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return CustomScaffold(
      appBar: AppBar(
        elevation: 0,
        title: const Text('Feed'),
        leading: IconButton(
          icon: const Icon(Icons.person),
          onPressed: () {
            if (userId != null) {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => ProfilePage(userId: userId!),
                ),
              );
            } else {
              _showErrorToast("User ID not found.");
            }
          },
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.notifications),
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => NotificationsPage(),
                ),
              );
            },
          ),
          IconButton(
            icon: const Icon(Icons.calendar_month),
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => CalendarPage(),
                ),
              );
            },
          ),
        ],
      ),
      body: Column(
        children: [
          // Search bar
          _buildSearchBar(theme),
          // Sorting Filter
          _buildSortingFilter(),
          // Event List
          Expanded(
            child: isLoading
                ? const Center(child: CircularProgressIndicator())
                : events.isEmpty
                ? const Center(child: Text("No events available."))
                : RefreshIndicator(
              onRefresh: _fetchEvents,
              child: ListView.builder(
                itemCount: events.length,
                itemBuilder: (context, index) {
                  return _buildEventCard(events[index]);
                },
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSearchBar(ThemeData theme) {
    return Padding(
      padding: const EdgeInsets.all(16.0),
      child: GestureDetector(
        onTap: () {
          Navigator.of(context).push(_createSearchRoute());
        },
        child: Container(
          height: 50,
          decoration: BoxDecoration(
            color: theme.colorScheme.surface,
            borderRadius: BorderRadius.circular(30),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.1),
                blurRadius: 8,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: Row(
            children: [
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 16.0),
                child: Icon(Icons.search),
              ),
              Text(
                "Search users or clubs...",
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.hintColor,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSortingFilter() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16.0),
      child: Row(
        children: [
          const Text("Sort by:"),
          const SizedBox(width: 8),
          DropdownButton<String>(
            value: sortOrder,
            onChanged: (value) {
              setState(() {
                sortOrder = value!;
                _fetchEvents(); // Re-fetch events based on the new order
              });
            },
            items: ["Latest First", "Oldest First"]
                .map<DropdownMenuItem<String>>((String value) {
              return DropdownMenuItem<String>(
                value: value,
                child: Text(value),
              );
            }).toList(),
          ),
        ],
      ),
    );
  }

  Widget _buildEventCard(Event event) {
    String eventTimeDisplay = event.eventTimeFrame == 'All Day'
        ? "All Day"
        : event.eventTimeFrame ?? "No Time Provided";

      return GestureDetector(
          onTap: () {
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (context) => EventPage(event: event),
              ),
            );
          },

        child:  Card(
      elevation: 4,
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Event Name
            Text(
              event.eventName ?? "No Name",
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
              overflow: TextOverflow.ellipsis,
            ),
            const SizedBox(height: 4),

            // Club Name
            FutureBuilder<String>(
              future: ClubsCollection().getClubName(event.clubID),
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return Text(
                    "Loading club...",
                    style: TextStyle(fontSize: 14, color: Colors.grey[600]),
                  );
                }
                if (snapshot.hasError) {
                  return Text(
                    "Unknown Club",
                    style: TextStyle(fontSize: 14, color: Colors.grey[600]),
                  );
                }
                return Text(
                  snapshot.data ?? "Unknown Club",
                  style: TextStyle(fontSize: 14, color: Colors.grey[600]),
                );
              },
            ),
            const SizedBox(height: 8),

            // Event Date and Time
            Row(
              children: [
                const Icon(Icons.access_time_rounded, size: 16, color: Colors.grey),
                const SizedBox(width: 4),
                Text(
                  "${event.eventDate?.toDate().toLocal().toString().split(' ')[0]} • $eventTimeDisplay",
                  style: TextStyle(fontSize: 14, color: Colors.grey[600]),
                ),
              ],
            ),
            const SizedBox(height: 8),

            // Location
            Row(
              children: [
                const Icon(Icons.location_on, size: 16, color: Colors.grey),
                const SizedBox(width: 4),
                Expanded(
                  child: Text(
                    event.location ?? "No Location",
                    style: TextStyle(fontSize: 14, color: Colors.grey[700]),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            // Description (Truncated)
            Text(
              event.description != null
                  ? (event.description.length > 50
                  ? "${event.description.substring(0, 50)}..."
                  : event.description)
                  : "No Description",
              style: const TextStyle(fontSize: 14),
              overflow: TextOverflow.ellipsis,
            ),

            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                IconButton(
                  icon: const Icon(Icons.favorite_border, color: Colors.pink),
                  onPressed: () {
                    // Handle like button action
                    _showErrorToast("Liked event: ${event.eventName}");
                  },
                ),
                IconButton(
                  icon: Icon(Icons.share, color: Theme.of(context).colorScheme.primary),
                  onPressed: () {
                    // Handle share button action
                  },
                ),
              ],
            ),
          ],
        ),
      ),
    )
    );
  }

  // Route builder for smooth slide-up transition
  Route _createSearchRoute() {
    return PageRouteBuilder(
      pageBuilder: (context, animation, secondaryAnimation) =>
      const SearchPage(),
      transitionsBuilder:
          (context, animation, secondaryAnimation, child) {
        const begin = Offset(0.0, 1.0); // Slide from bottom
        const end = Offset.zero; // End at current position
        const curve = Curves.easeInOut;

        final tween =
        Tween(begin: begin, end: end).chain(CurveTween(curve: curve));
        final offsetAnimation = animation.drive(tween);

        return SlideTransition(
          position: offsetAnimation,
          child: child,
        );
      },
    );
  }

  void _showErrorToast(String message) {
    Fluttertoast.showToast(
      msg: message,
      toastLength: Toast.LENGTH_SHORT,
      gravity: ToastGravity.BOTTOM,
      backgroundColor: Colors.red,
      textColor: Colors.white,
    );
  }
}
