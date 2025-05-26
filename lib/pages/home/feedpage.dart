import 'package:cached_network_image/cached_network_image.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:fluttertoast/fluttertoast.dart';
import 'package:uni_hub/components/club.dart';
import 'package:uni_hub/components/event.dart';
import 'package:uni_hub/pages/events/chat_selection_screen.dart';
import 'package:uni_hub/pages/events/engagement.dart';
import 'package:uni_hub/pages/events/event_page.dart';
import 'package:uni_hub/pages/home/calendar_page.dart';
import 'package:uni_hub/pages/home/profile_page.dart';
import 'package:uni_hub/pages/home/search_page.dart';
import 'package:uni_hub/services/recommendation_service.dart';

import '../../themes/custom_scaffold.dart';
import 'notifications_page.dart';

class FeedPage extends StatefulWidget {
  const FeedPage({super.key});

  @override
  State<FeedPage> createState() => _FeedPageState();
}

class _FeedPageState extends State<FeedPage> {
  bool hasUnreadNotifications = false;
  late String userId;
  List<Event> events = [];
  bool isLoading = true;
  String sortOrder = "Latest First";
  List<Event> recommendedEvents = [];
  List<Event> popularEvents = [];
  Map<String, int> popularEngagementCounts = {};

  @override
  void initState() {
    super.initState();
    _getUserId();
    _fetchEvents();
    _listenForUnreadNotifications();
  }

  void _getUserId() {
    final user = FirebaseAuth.instance.currentUser;
    if (user != null) {
      setState(() {
        userId = user.uid;
        // userId = "1hclr1gJYVmer7spD8CU"; // For testing
      });
    }
  }

  Future<void> _fetchEvents() async {
    try {
      await EventCollection().updateEventStatus();
      final allEvents = await EventCollection().getUpcomingEvents();
      print('All Events: ${allEvents.length}');

      Map<String, List<String>> feedData;
      try {
        feedData = await RecommendationService.fetchFeed(userId);
        print('Feed Data: $feedData');
      } catch (e) {
        print('Feed Fetch Error: $e');
        _showErrorToast(
            'Failed to load personalized feed. Showing all events.');
        feedData = {'personalized': [], 'popular': [], 'latest': []};
      }

      final personalizedIDs = feedData['personalized'] ?? [];
      final popularIDs = feedData['popular'] ?? [];
      final latestIDs = feedData['latest'] ?? [];

      recommendedEvents =
          allEvents.where((e) => personalizedIDs.contains(e.eventID)).toList();
      popularEvents = allEvents
          .where((e) =>
              popularIDs.contains(e.eventID) &&
              !personalizedIDs.contains(e.eventID))
          .toList();
      events = allEvents
          .where((e) =>
              latestIDs.contains(e.eventID) &&
              !personalizedIDs.contains(e.eventID) &&
              !popularIDs.contains(e.eventID))
          .toList();

      try {
        final popularData =
            await RecommendationService.fetchPopularEventsWithCounts();
        popularEngagementCounts = {
          for (var item in popularData) item['eventID']: item['engagements']
        };
      } catch (e) {
        print('Popular Events Fetch Error: $e');
        _showErrorToast('Failed to load popular event stats.');
        popularEngagementCounts = {};
      }

      if (sortOrder == "Latest First") {
        recommendedEvents.sort((a, b) => b.postedAt.compareTo(a.postedAt));
        popularEvents.sort((a, b) => b.postedAt.compareTo(a.postedAt));
        events.sort((a, b) => a.postedAt.compareTo(b.postedAt));
      } else {
        recommendedEvents.sort((a, b) => a.postedAt.compareTo(b.postedAt));
        popularEvents.sort((a, b) => a.postedAt.compareTo(b.postedAt));
        events.sort((a, b) => b.postedAt.compareTo(a.postedAt));
      }

      setState(() => isLoading = false);
    } catch (e) {
      print('Fetch Events Error: $e');
      _showErrorToast('Failed to load events.');
      setState(() {
        recommendedEvents = [];
        popularEvents = [];
        events = [];
        isLoading = false;
      });
    }
  }

  Future<String> _getEventTag(Event event) async {
    final friendSnapshot = await FirebaseFirestore.instance
        .collection('friendships')
        .where('user1', isEqualTo: userId)
        .get();
    final friendIds = friendSnapshot.docs.map((doc) => doc['user2']).toList();

    final engagementSnapshot = await FirebaseFirestore.instance
        .collection('events')
        .doc(event.eventID)
        .collection('engagements')
        .where('userID',
            whereIn: friendIds.isNotEmpty
                ? friendIds
                : ["dummy"]) // Avoid empty whereIn
        .where('type', isEqualTo: 'like')
        .get();
    if (engagementSnapshot.docs.isNotEmpty) return "❤️ Liked by ur friend";

    if (recommendedEvents.contains(event)) return "🎯 For you";
    if (popularEvents.contains(event))
      return "🔥 Hot trending (${popularEngagementCounts[event.eventID] ?? 0} likes)";
    if (events.contains(event)) return "🆕 New";
    return "🗓 Event"; // Default tag if none match
  }

  Widget _buildPopularEventCard(Event event, {required String tag}) {
    String eventTimeDisplay;
    if (event.isAllDay) {
      eventTimeDisplay = "All Day";
    } else {
      final startTime = TimeOfDay.fromDateTime(event.eventDate.toDate());
      final endTime = TimeOfDay.fromDateTime(event.endDate.toDate());
      eventTimeDisplay =
          "${startTime.format(context)} - ${endTime.format(context)}";
    }

    final deepLink = 'unihub://event/${event.eventID}';
    final encodedImageUrl = Uri.encodeFull(event.eventImgUrl);

    return GestureDetector(
      onTap: () {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) =>
                EventPage(event: event, isAdmin: event.postedBy == userId),
          ),
        );
      },
      child: Card(
        elevation: 4,
        margin: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(15),
          side: BorderSide(color: Colors.grey.shade200, width: 1),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ClipRRect(
              borderRadius:
                  const BorderRadius.vertical(top: Radius.circular(15)),
              child: event.eventImgUrl.isNotEmpty &&
                      event.eventImgUrl != "no image"
                  ? CachedNetworkImage(
                      imageUrl: encodedImageUrl,
                      height: 88,
                      width: double.infinity,
                      fit: BoxFit.cover,
                      placeholder: (context, url) => Container(
                        height: 90,
                        color: Colors.grey.shade200,
                        child: const Center(child: CircularProgressIndicator()),
                      ),
                      errorWidget: (context, url, error) {
                        print("Failed to load image: $url, Error: $error");
                        return Container(
                          height: 90,
                          color: Colors.grey.shade200,
                          child: Icon(Icons.image_not_supported,
                              color: Colors.grey.shade500, size: 40),
                        );
                      },
                    )
                  : Container(
                      height: 90,
                      color: Colors.grey.shade200,
                      child: Icon(Icons.event,
                          color: Colors.grey.shade500, size: 40),
                    ),
            ),
            Padding(
              padding: const EdgeInsets.all(3.0), // Reduced from 4 to 3
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Text(
                          event.eventName,
                          style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: Colors.black87), // Reduced from 14 to 13
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      const SizedBox(width: 3), // Reduced from 4 to 3
                      FutureBuilder<String>(
                        future: ClubsCollection().getClubName(event.clubID),
                        builder: (context, snapshot) {
                          return Chip(
                            label: Text(snapshot.data ?? "Club",
                                style: const TextStyle(
                                    fontSize: 7,
                                    color:
                                        Colors.white)), // Reduced from 8 to 7
                            backgroundColor:
                                Theme.of(context).colorScheme.primary,
                            padding: const EdgeInsets.symmetric(
                                horizontal: 3, vertical: 1),
                          );
                        },
                      ),
                    ],
                  ),
                  const SizedBox(height: 1), // Reduced from 2 to 1
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                    decoration: BoxDecoration(
                      color: Colors.deepPurple.shade100,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      tag,
                      style: const TextStyle(
                          fontSize: 7,
                          fontWeight: FontWeight.w600,
                          color: Colors.deepPurple), // Reduced from 8 to 7
                    ),
                  ),
                  const SizedBox(height: 1), // Reduced from 2 to 1
                  Row(
                    children: [
                      Icon(Icons.calendar_today,
                          size: 9,
                          color: Colors.grey.shade600), // Reduced from 10 to 9
                      const SizedBox(width: 3), // Reduced from 4 to 3
                      Expanded(
                        child: Text(
                          "${event.eventDate.toDate().toLocal().toString().split(' ')[0]} • $eventTimeDisplay",
                          style: TextStyle(
                              fontSize: 9,
                              color:
                                  Colors.grey.shade700), // Reduced from 10 to 9
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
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
            Navigator.push(
              context,
              MaterialPageRoute(
                  builder: (context) => ProfilePage(userId: userId)),
            );
          },
        ),
        actions: [
          notificationsIcon(),
          IconButton(
            icon: const Icon(Icons.calendar_month),
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                    builder: (context) => CalendarPage(userID: userId)),
              );
            },
          ),
        ],
      ),
      body: Column(
        children: [
          _buildSearchBar(theme),
          _buildSortingFilter(),
          Expanded(
            child: isLoading
                ? const Center(child: CircularProgressIndicator())
                : recommendedEvents.isEmpty &&
                        popularEvents.isEmpty &&
                        events.isEmpty
                    ? Center(
                        child: Text(
                          "No events yet 😕",
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                      )
                    : RefreshIndicator(
                        onRefresh: _fetchEvents,
                        child: ListView(
                          children: [
                            if (popularEvents.isNotEmpty) ...[
                              Padding(
                                padding: const EdgeInsets.all(12.0),
                                child: Text("🔥 Popular Events",
                                    style: Theme.of(context)
                                        .textTheme
                                        .titleMedium!
                                        .copyWith(fontWeight: FontWeight.bold)),
                              ),
                              SizedBox(
                                height:
                                    180, // Reduced height to fit tighter layout
                                child: ListView.builder(
                                  scrollDirection: Axis.horizontal,
                                  itemCount: popularEvents.length,
                                  itemBuilder: (context, index) {
                                    final event = popularEvents[index];
                                    return FutureBuilder<String>(
                                      future: _getEventTag(event),
                                      builder: (context, snapshot) {
                                        return Container(
                                          width: 280,
                                          margin: const EdgeInsets.symmetric(
                                              horizontal: 8),
                                          child: _buildPopularEventCard(event,
                                              tag: snapshot.data ?? ""),
                                        );
                                      },
                                    );
                                  },
                                ),
                              ),
                            ],
                            if (recommendedEvents.isNotEmpty) ...[
                              Padding(
                                padding: const EdgeInsets.all(12.0),
                                child: Text("🎯 For You",
                                    style: Theme.of(context)
                                        .textTheme
                                        .titleMedium!
                                        .copyWith(fontWeight: FontWeight.bold)),
                              ),
                              ...recommendedEvents
                                  .map((event) => FutureBuilder<String>(
                                        future: _getEventTag(event),
                                        builder: (context, snapshot) {
                                          return _buildEventCard(event,
                                              tag: snapshot.data ?? "");
                                        },
                                      ))
                                  .toList(),
                            ],
                            if (events.isNotEmpty) ...[
                              Padding(
                                padding: const EdgeInsets.all(12.0),
                                child: Text("🗓 Upcoming Events",
                                    style: Theme.of(context)
                                        .textTheme
                                        .titleLarge!
                                        .copyWith(fontWeight: FontWeight.bold)),
                              ),
                              ...events
                                  .map((event) => FutureBuilder<String>(
                                        future: _getEventTag(event),
                                        builder: (context, snapshot) {
                                          return _buildEventCard(event,
                                              tag: snapshot.data ?? "");
                                        },
                                      ))
                                  .toList(),
                            ],
                          ],
                        ),
                      ),
          ),
        ],
      ),
    );
  }

  Widget _buildEventCard(Event event, {required String tag}) {
    String eventTimeDisplay;
    if (event.isAllDay) {
      eventTimeDisplay = "All Day";
    } else {
      final startTime = TimeOfDay.fromDateTime(event.eventDate.toDate());
      final endTime = TimeOfDay.fromDateTime(event.endDate.toDate());
      eventTimeDisplay =
          "${startTime.format(context)} - ${endTime.format(context)}";
    }

    final deepLink = 'unihub://event/${event.eventID}';
    final encodedImageUrl = Uri.encodeFull(event.eventImgUrl);

    return GestureDetector(
      onTap: () {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) =>
                EventPage(event: event, isAdmin: event.postedBy == userId),
          ),
        );
      },
      child: Card(
        elevation: 4,
        margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(15),
          side: BorderSide(color: Colors.grey.shade200, width: 1),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ClipRRect(
              borderRadius:
                  const BorderRadius.vertical(top: Radius.circular(15)),
              child: event.eventImgUrl.isNotEmpty &&
                      event.eventImgUrl != "no image"
                  ? CachedNetworkImage(
                      imageUrl: encodedImageUrl,
                      height: 200,
                      width: double.infinity,
                      fit: BoxFit.cover,
                      placeholder: (context, url) => Container(
                        height: 200,
                        color: Colors.grey.shade200,
                        child: const Center(child: CircularProgressIndicator()),
                      ),
                      errorWidget: (context, url, error) {
                        print("Failed to load image: $url, Error: $error");
                        return Container(
                          height: 200,
                          color: Colors.grey.shade200,
                          child: Icon(Icons.image_not_supported,
                              color: Colors.grey.shade500, size: 50),
                        );
                      },
                    )
                  : Container(
                      height: 200,
                      color: Colors.grey.shade200,
                      child: Icon(Icons.event,
                          color: Colors.grey.shade500, size: 50),
                    ),
            ),
            Padding(
              padding: const EdgeInsets.all(16.0),
              child: ConstrainedBox(
                constraints: const BoxConstraints(
                    maxHeight: 250), // Limit total height of content
                child: SingleChildScrollView(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: Text(
                              event.eventName,
                              style: const TextStyle(
                                  fontSize: 20,
                                  fontWeight: FontWeight.w700,
                                  color: Colors.black87),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          const SizedBox(width: 8),
                          FutureBuilder<String>(
                            future: ClubsCollection().getClubName(event.clubID),
                            builder: (context, snapshot) {
                              return Chip(
                                label: Text(snapshot.data ?? "Club",
                                    style: const TextStyle(
                                        fontSize: 12, color: Colors.white)),
                                backgroundColor:
                                    Theme.of(context).colorScheme.primary,
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 8, vertical: 4),
                              );
                            },
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 4),
                        decoration: BoxDecoration(
                          color: Colors.deepPurple.shade100,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          tag,
                          style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: Colors.deepPurple),
                        ),
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Icon(Icons.calendar_today,
                              size: 16, color: Colors.grey.shade600),
                          const SizedBox(width: 8),
                          Text(
                            "${event.eventDate.toDate().toLocal().toString().split(' ')[0]} • $eventTimeDisplay",
                            style: TextStyle(
                                fontSize: 14, color: Colors.grey.shade700),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Icon(Icons.location_on,
                              size: 16, color: Colors.grey.shade600),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              event.location,
                              style: TextStyle(
                                  fontSize: 14, color: Colors.grey.shade700),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Text(
                        event.description.length > 100
                            ? "${event.description.substring(0, 100)}..."
                            : event.description,
                        style: TextStyle(
                            fontSize: 14,
                            color: Colors.grey.shade800,
                            height: 1.4),
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 8),
                      if (event.tags.isNotEmpty) ...[
                        Wrap(
                          spacing: 8,
                          children: event.tags
                              .map((tag) => Chip(
                                    label: Text(tag,
                                        style: const TextStyle(fontSize: 12)),
                                    backgroundColor: Colors.grey.shade200,
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 4),
                                  ))
                              .toList(),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
            Divider(height: 1, color: Colors.grey.shade300),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  FutureBuilder<bool>(
                    future: EngagementsCollection()
                        .isLikedByUser(eventID: event.eventID, userID: userId),
                    builder: (context, snapshot) {
                      bool isLiked = snapshot.data ?? false;
                      return Row(
                        children: [
                          IconButton(
                            icon: Icon(
                              isLiked ? Icons.favorite : Icons.favorite_border,
                              color: isLiked ? Colors.pink : Colors.grey,
                              size: 24,
                            ),
                            onPressed: () async {
                              await EngagementsCollection().toggleLike(
                                  eventID: event.eventID, userID: userId);
                              setState(() {});
                            },
                          ),
                          FutureBuilder<int>(
                            future: EngagementsCollection()
                                .countEngagementsByType(
                                    eventID: event.eventID,
                                    engagementType: 'like'),
                            builder: (context, snapshot) {
                              int likesCount = snapshot.data ?? 0;
                              return Text("$likesCount Likes",
                                  style: TextStyle(
                                      color: Colors.grey.shade700,
                                      fontSize: 14));
                            },
                          ),
                        ],
                      );
                    },
                  ),
                  IconButton(
                    icon: Icon(Icons.share,
                        color: Colors.grey.shade700, size: 24),
                    onPressed: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                            builder: (context) =>
                                ChatSelectionScreen(deepLink: deepLink)),
                      );
                    },
                  ),
                ],
              ),
            ),
          ],
        ),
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
                color: Colors.black.withValues(alpha: 0.1),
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
                child: Text(
                  value,
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              );
            }).toList(),
          ),
        ],
      ),
    );
  }

// Route builder for smooth slide-up transition
  Route _createSearchRoute() {
    return PageRouteBuilder(
      pageBuilder: (context, animation, secondaryAnimation) =>
          const SearchPage(),
      transitionsBuilder: (context, animation, secondaryAnimation, child) {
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

  void _listenForUnreadNotifications() {
    FirebaseFirestore.instance
        .collection('notifications')
        .where('receiverId', isEqualTo: userId)
        .where('isRead', isEqualTo: false)
        .snapshots()
        .listen((snapshot) {
      setState(() {
        hasUnreadNotifications =
            snapshot.docs.isNotEmpty; // This ensures the UI updates
      });
    });
  }

  Widget notificationsIcon() {
    return Stack(
      children: [
        IconButton(
          icon: Icon(Icons.notifications),
          onPressed: () async {
            await Navigator.push(
              context,
              MaterialPageRoute(builder: (context) => NotificationsPage()),
            );
            // _listenForUnreadNotifications();
          },
        ),
        if (hasUnreadNotifications) // Conditionally show red dot
          Positioned(
            right: 10, // Adjust position as needed
            top: 10,
            child: Container(
              width: 10,
              height: 10,
              decoration: BoxDecoration(
                color: Colors.red,
                shape: BoxShape.circle,
              ),
            ),
          ),
      ],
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
