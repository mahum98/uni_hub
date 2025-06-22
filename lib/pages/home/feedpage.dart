import 'package:cached_network_image/cached_network_image.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:fluttertoast/fluttertoast.dart';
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

  // Caches:
  List<String> friendIds = [];
  Map<String, String> clubNamesCache = {}; // clubID -> clubName
  Map<String, String> eventTagsCache = {}; // eventID -> computed tag

  @override
  void initState() {
    super.initState();
    _getUserIdAndInit();
  }

  void _getUserIdAndInit() {
    final user = FirebaseAuth.instance.currentUser;
    if (user != null) {
      userId = user.uid;
      _listenForUnreadNotifications();
      _fetchFriendIds().then((_) {
        _fetchEvents();
      });
    } else {
      // Handle unauthenticated case if needed
    }
  }

  Future<void> _fetchFriendIds() async {
    try {
      final snap = await FirebaseFirestore.instance
          .collection('friendships')
          .where('user1', isEqualTo: userId)
          .get();
      friendIds = snap.docs.map((doc) => doc['user2'] as String).toList();
      // If empty, friendIds remains empty; downstream checks handle empty.
    } catch (e) {
      print('Error fetching friend IDs: $e');
      friendIds = [];
    }
  }

  Future<void> _fetchEvents() async {
    setState(() {
      isLoading = true;
      // Clear caches for this load
      clubNamesCache.clear();
      eventTagsCache.clear();
    });
    try {
      // Update statuses
      await EventCollection().updateEventStatus();
      final allEvents = await EventCollection().getUpcomingEvents();
      print('All Events: ${allEvents.length}');

      // Fetch feed IDs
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

      // Fetch popular engagement counts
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

      // Sort lists
      _sortEventLists();

      // Prefetch club names
      await _prefetchClubNames([
        ...recommendedEvents.map((e) => e.clubID),
        ...popularEvents.map((e) => e.clubID),
        ...events.map((e) => e.clubID),
      ]);

      // Compute tags for each event
      await _computeAllEventTags();

      setState(() {
        isLoading = false;
      });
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

  void _sortEventLists() {
    if (sortOrder == "Latest First") {
      recommendedEvents.sort((a, b) => b.postedAt.compareTo(a.postedAt));
      popularEvents.sort((a, b) => b.postedAt.compareTo(a.postedAt));
      events.sort((a, b) => b.postedAt.compareTo(a.postedAt));
    } else {
      recommendedEvents.sort((a, b) => a.postedAt.compareTo(b.postedAt));
      popularEvents.sort((a, b) => a.postedAt.compareTo(b.postedAt));
      events.sort((a, b) => a.postedAt.compareTo(b.postedAt));
    }
  }

  Future<void> _prefetchClubNames(List<String> clubIds) async {
    final uniqueIds =
        clubIds.toSet().where((id) => !clubNamesCache.containsKey(id)).toList();
    if (uniqueIds.isEmpty) return;

    // Firestore limits whereIn to <=10; chunk if needed
    final chunks = <List<String>>[];
    for (var i = 0; i < uniqueIds.length; i += 10) {
      chunks.add(uniqueIds.sublist(
          i, i + 10 > uniqueIds.length ? uniqueIds.length : i + 10));
    }
    for (var chunk in chunks) {
      try {
        final snap = await FirebaseFirestore.instance
            .collection('clubs')
            .where(FieldPath.documentId, whereIn: chunk)
            .get();
        for (var doc in snap.docs) {
          final data = doc.data();
          final name = data['clubName'] as String? ?? '';
          clubNamesCache[doc.id] = name;
        }
      } catch (e) {
        print('Error prefetching club names for $chunk: $e');
      }
    }
  }

  Future<void> _computeAllEventTags() async {
    // For each event in all three lists, compute tag once
    List<Event> all = [...recommendedEvents, ...popularEvents, ...events];
    for (var event in all) {
      final tag = await _getEventTag(event);
      eventTagsCache[event.eventID] = tag;
      // Update state incrementally for UI refresh
      if (mounted) {
        setState(() {});
      }
    }
  }

  Future<String> _getEventTag(Event event) async {
    // 1) Check if liked by friend
    // If no friends, skip query
    if (friendIds.isNotEmpty) {
      try {
        final engagementSnapshot = await FirebaseFirestore.instance
            .collection('events')
            .doc(event.eventID)
            .collection('engagements')
            .where('userID', whereIn: friendIds)
            .where('type', isEqualTo: 'like')
            .limit(1)
            .get();
        if (engagementSnapshot.docs.isNotEmpty) {
          return "❤️ Liked by your friend";
        }
      } catch (e) {
        print('Error checking friend likes for ${event.eventID}: $e');
      }
    }
    // 2) Personalized
    if (recommendedEvents.contains(event)) {
      return "🎯 For you";
    }
    // 3) Popular
    if (popularEvents.contains(event)) {
      final count = popularEngagementCounts[event.eventID] ?? 0;
      return "🔥 Hot (${count} likes)";
    }
    // 4) New
    if (events.contains(event)) {
      return "🆕 New";
    }
    return "🗓 Event";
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
                                height: 200,
                                child: ListView.builder(
                                  scrollDirection: Axis.horizontal,
                                  itemCount: popularEvents.length,
                                  itemBuilder: (context, index) {
                                    final event = popularEvents[index];
                                    final tag =
                                        eventTagsCache[event.eventID] ?? "";
                                    final clubName =
                                        clubNamesCache[event.clubID] ?? "Club";
                                    return Container(
                                      width: 300,
                                      margin: const EdgeInsets.symmetric(
                                          horizontal: 8),
                                      child: _buildPopularEventCard(event,
                                          tag: tag, clubName: clubName),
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
                              ...recommendedEvents.map((event) {
                                final tag = eventTagsCache[event.eventID] ?? "";
                                final clubName =
                                    clubNamesCache[event.clubID] ?? "Club";
                                return _buildEventCard(event,
                                    tag: tag, clubName: clubName);
                              }).toList(),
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
                              ...events.map((event) {
                                final tag = eventTagsCache[event.eventID] ?? "";
                                final clubName =
                                    clubNamesCache[event.clubID] ?? "Club";
                                return _buildEventCard(event,
                                    tag: tag, clubName: clubName);
                              }).toList(),
                            ],
                          ],
                        ),
                      ),
          ),
        ],
      ),
    );
  }

  Widget _buildPopularEventCard(Event event,
      {required String tag, required String clubName}) {
    // Improved UI: gradient overlay, clear tag & club name overlayed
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
        elevation: 6,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
        ),
        clipBehavior: Clip.hardEdge,
        child: Stack(
          children: [
            // Background image
            Positioned.fill(
              child: event.eventImgUrl.isNotEmpty &&
                      event.eventImgUrl != "no image"
                  ? CachedNetworkImage(
                      imageUrl: encodedImageUrl,
                      fit: BoxFit.cover,
                      placeholder: (context, url) => Container(
                        color: Colors.grey.shade200,
                        child: const Center(child: CircularProgressIndicator()),
                      ),
                      errorWidget: (context, url, error) {
                        print("Failed to load image: $url, Error: $error");
                        return Container(
                          color: Colors.grey.shade200,
                          child: Icon(Icons.image_not_supported,
                              color: Colors.grey.shade500, size: 50),
                        );
                      },
                    )
                  : Container(
                      color: Colors.grey.shade200,
                      child: Icon(Icons.event,
                          color: Colors.grey.shade500, size: 50),
                    ),
            ),
            // Dark gradient overlay bottom
            Positioned.fill(
              child: Container(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Colors.transparent,
                      Colors.black.withOpacity(0.6),
                    ],
                  ),
                ),
              ),
            ),
            // Content at bottom
            Positioned(
              bottom: 8,
              left: 8,
              right: 8,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Club name
                  Text(
                    clubName,
                    style: const TextStyle(
                        color: Colors.white,
                        fontSize: 12,
                        fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 4),
                  // Event name
                  Text(
                    event.eventName,
                    style: const TextStyle(
                        color: Colors.white,
                        fontSize: 16,
                        fontWeight: FontWeight.bold),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 4),
                  // Tag and time row
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(
                          color: Colors.deepPurple.shade300.withOpacity(0.8),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          tag,
                          style: const TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w600,
                              color: Colors.white),
                        ),
                      ),
                      Row(
                        children: [
                          const Icon(Icons.calendar_today,
                              size: 12, color: Colors.white70),
                          const SizedBox(width: 4),
                          Text(
                            "${event.eventDate.toDate().toLocal().toString().split(' ')[0]}",
                            style: const TextStyle(
                                fontSize: 10, color: Colors.white70),
                          ),
                        ],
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

  Widget _buildEventCard(Event event,
      {required String tag, required String clubName}) {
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
            // Image
            ClipRRect(
              borderRadius:
                  const BorderRadius.vertical(top: Radius.circular(15)),
              child: event.eventImgUrl.isNotEmpty &&
                      event.eventImgUrl != "no image"
                  ? CachedNetworkImage(
                      imageUrl: encodedImageUrl,
                      height: 180,
                      width: double.infinity,
                      fit: BoxFit.cover,
                      placeholder: (context, url) => Container(
                        height: 180,
                        color: Colors.grey.shade200,
                        child: const Center(child: CircularProgressIndicator()),
                      ),
                      errorWidget: (context, url, error) {
                        print("Failed to load image: $url, Error: $error");
                        return Container(
                          height: 180,
                          color: Colors.grey.shade200,
                          child: Icon(Icons.image_not_supported,
                              color: Colors.grey.shade500, size: 50),
                        );
                      },
                    )
                  : Container(
                      height: 180,
                      color: Colors.grey.shade200,
                      child: Icon(Icons.event,
                          color: Colors.grey.shade500, size: 50),
                    ),
            ),
            Padding(
              padding: const EdgeInsets.all(16.0),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 250),
                child: SingleChildScrollView(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Title + club
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: Text(
                              event.eventName,
                              style: const TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.w700,
                                  color: Colors.black87),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 8, vertical: 4),
                            decoration: BoxDecoration(
                              color: Theme.of(context).colorScheme.primary,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Text(clubName,
                                style: const TextStyle(
                                    fontSize: 12, color: Colors.white)),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      // Tag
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
                      // Date & time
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
                      // Location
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
                      // Description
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
                      // Tags chips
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
              });
              _fetchEvents(); // Re-fetch events based on the new order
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
      if (mounted) {
        setState(() {
          hasUnreadNotifications = snapshot.docs.isNotEmpty;
        });
      }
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
          },
        ),
        if (hasUnreadNotifications)
          Positioned(
            right: 10,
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
