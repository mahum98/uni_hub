import 'dart:async';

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

class _FeedPageState extends State<FeedPage>
    with AutomaticKeepAliveClientMixin {
  bool hasUnreadNotifications = false;
  late String userId;
  List<Event> events = [];
  bool isLoading = true;
  String sortOrder = "Latest First"; // Default sorting order
  List<Event> recommendedEvents = [];
  List<Event> popularEvents = [];
  DateTime? _lastFetchTime;
  static const Duration _cacheDuration = Duration(minutes: 5);
  final _debounce = Debouncer(milliseconds: 500);

  @override
  bool get wantKeepAlive => true;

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
      setState(() => userId = user.uid);
    }
  }

  Future<void> _fetchEvents() async {
    if (_lastFetchTime != null &&
        DateTime.now().difference(_lastFetchTime!) < _cacheDuration &&
        events.isNotEmpty) {
      return;
    }

    setState(() => isLoading = true);

    List<Event> allEvents = [];
    List<Event> recommended = [];
    List<Event> popular = [];
    List<Event> remaining = [];

    try {
      await EventCollection().updateEventStatus();
      allEvents = await EventCollection().getUpcomingEvents();

      final recIDs = await RecommendationService.fetchRecommendedEvents(userId);
      final popIDs = await RecommendationService.fetchPopularEvents();

      recommended = allEvents.where((e) => recIDs.contains(e.eventID)).toList();
      popular = allEvents
          .where(
              (e) => popIDs.contains(e.eventID) && !recIDs.contains(e.eventID))
          .toList();

      final used = {
        ...recommended.map((e) => e.eventID),
        ...popular.map((e) => e.eventID)
      };
      remaining = allEvents.where((e) => !used.contains(e.eventID)).toList();

      remaining.sort((a, b) {
        final aTs = a.postedAt ?? DateTime.fromMillisecondsSinceEpoch(0);
        final bTs = b.postedAt ?? DateTime.fromMillisecondsSinceEpoch(0);
        return sortOrder == "Latest First"
            ? bTs.toString().compareTo(aTs.toString())
            : aTs.toString().compareTo(bTs.toString());
      });
    } catch (e, st) {
      debugPrint("❌ Error in _fetchEvents(): $e\n$st");
    } finally {
      setState(() {
        events = remaining;
        recommendedEvents = recommended;
        popularEvents = popular;
        isLoading = false;
        _lastFetchTime = DateTime.now();
      });
    }
  }

  void _onSortChanged(String? value) {
    if (value == null) return;
    _debounce.run(() {
      setState(() => sortOrder = value);
      _fetchEvents();
    });
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final theme = Theme.of(context);

    return CustomScaffold(
      appBar: AppBar(
        elevation: 0,
        title: const Text('Feed'),
        leading: IconButton(
          icon: const Icon(Icons.person),
          onPressed: () => Navigator.push(
            context,
            MaterialPageRoute(
                builder: (context) => ProfilePage(userId: userId)),
          ),
        ),
        actions: [notificationsIcon(), _calendarIcon()],
      ),
      body: Column(
        children: [
          _buildSearchBar(theme),
          _buildSortingFilter(),
          Expanded(
            child: isLoading
                ? const Center(child: CircularProgressIndicator())
                : events.isEmpty &&
                        recommendedEvents.isEmpty &&
                        popularEvents.isEmpty
                    ? const Center(
                        child: Text("No events yet 😕",
                            style: TextStyle(fontSize: 18)))
                    : ListView(
                        children: [
                          if (recommendedEvents.isNotEmpty) ...[
                            const Padding(
                              padding: EdgeInsets.all(12.0),
                              child: Text("🎯 Recommended for You",
                                  style: TextStyle(
                                      fontSize: 20,
                                      fontWeight: FontWeight.bold)),
                            ),
                            ...recommendedEvents
                                .map((event) => _buildEventCard(event))
                                .toList(),
                          ],
                          if (popularEvents.isNotEmpty) ...[
                            const Padding(
                              padding: EdgeInsets.all(12.0),
                              child: Text("🔥 Popular Events",
                                  style: TextStyle(
                                      fontSize: 20,
                                      fontWeight: FontWeight.bold)),
                            ),
                            ...popularEvents
                                .map((event) => _buildEventCard(event))
                                .toList(),
                          ],
                          if (events.isNotEmpty) ...[
                            const Padding(
                              padding: EdgeInsets.all(12.0),
                              child: Text("🗓 Upcoming Events",
                                  style: TextStyle(
                                      fontSize: 20,
                                      fontWeight: FontWeight.bold)),
                            ),
                            ...events
                                .map((event) => _buildEventCard(event))
                                .toList(),
                          ],
                        ],
                      ),
          ),
        ],
      ),
    );
  }

  Widget _buildEventCard(Event event) {
    const eventTimeDisplay =
        "All Day"; // Simplified for optimization, adjust logic if needed
    final deepLink = 'unihub://event/${event.eventID}';
    final encodedImageUrl = Uri.encodeFull(event.eventImgUrl ?? '');

    return GestureDetector(
      onTap: () => Navigator.push(
        context,
        MaterialPageRoute(
          builder: (context) =>
              EventPage(event: event, isAdmin: event.postedBy == userId),
        ),
      ),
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
              child: CachedNetworkImage(
                imageUrl: encodedImageUrl,
                height: 200,
                width: double.infinity,
                fit: BoxFit.cover,
                placeholder: (context, url) => const SizedBox(
                    height: 200,
                    child: Center(child: CircularProgressIndicator())),
                errorWidget: (context, url, error) => const SizedBox(
                    height: 200,
                    child: Icon(Icons.image_not_supported,
                        color: Colors.grey, size: 50)),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(16.0),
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
                        builder: (context, snapshot) => Chip(
                          label: Text(snapshot.data ?? "Club",
                              style:
                                  TextStyle(fontSize: 12, color: Colors.white)),
                          backgroundColor:
                              Theme.of(context).colorScheme.primary,
                          padding: const EdgeInsets.symmetric(
                              horizontal: 8, vertical: 4),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Icon(Icons.calendar_today,
                          size: 16, color: Colors.grey.shade600),
                      SizedBox(width: 8),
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
                      SizedBox(width: 8),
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
                        fontSize: 14, color: Colors.grey.shade800, height: 1.4),
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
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
                      final isLiked = snapshot.data ?? false;
                      return Row(
                        children: [
                          IconButton(
                            icon: Icon(
                                isLiked
                                    ? Icons.favorite
                                    : Icons.favorite_border,
                                color: isLiked ? Colors.pink : Colors.grey,
                                size: 24),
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
                            builder: (context, snapshot) => Text(
                              "${snapshot.data ?? 0} Likes",
                              style: const TextStyle(
                                  color: Colors.grey, fontSize: 14),
                            ),
                          ),
                        ],
                      );
                    },
                  ),
                  IconButton(
                    icon: const Icon(Icons.share, color: Colors.grey, size: 24),
                    onPressed: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                          builder: (context) =>
                              ChatSelectionScreen(deepLink: deepLink)),
                    ),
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
        onTap: () => Navigator.of(context).push(_createSearchRoute()),
        child: Container(
          height: 50,
          decoration: BoxDecoration(
            color: theme.colorScheme.surface,
            borderRadius: BorderRadius.circular(30),
            boxShadow: const [
              BoxShadow(
                  color: Colors.black12, blurRadius: 8, offset: Offset(0, 2))
            ],
          ),
          child: const Row(
            children: [
              Padding(
                  padding: EdgeInsets.symmetric(horizontal: 16.0),
                  child: Icon(Icons.search)),
              Text("Search users or clubs...",
                  style: TextStyle(color: Colors.grey)),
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
            onChanged: _onSortChanged,
            items: ["Latest First", "Oldest First"]
                .map<DropdownMenuItem<String>>((String value) =>
                    DropdownMenuItem<String>(value: value, child: Text(value)))
                .toList(),
          ),
        ],
      ),
    );
  }

  Route _createSearchRoute() {
    return PageRouteBuilder(
      pageBuilder: (context, animation, secondaryAnimation) =>
          const SearchPage(),
      transitionsBuilder: (context, animation, secondaryAnimation, child) {
        const begin = Offset(0.0, 1.0);
        const end = Offset.zero;
        const curve = Curves.easeInOut;
        final tween =
            Tween(begin: begin, end: end).chain(CurveTween(curve: curve));
        return SlideTransition(position: animation.drive(tween), child: child);
      },
    );
  }

  void _listenForUnreadNotifications() {
    FirebaseFirestore.instance
        .collection('notifications')
        .where('receiverId', isEqualTo: userId)
        .where('isRead', isEqualTo: false)
        .snapshots()
        .timeout(const Duration(seconds: 5), onTimeout: (sink) {})
        .distinct()
        .listen((snapshot) {
      if (mounted) {
        setState(() => hasUnreadNotifications = snapshot.docs.isNotEmpty);
      }
    },
            onError: (e) => debugPrint("Notification error: $e"),
            cancelOnError: true);
  }

  Widget _calendarIcon() {
    return IconButton(
      icon: const Icon(Icons.calendar_month),
      onPressed: () => Navigator.push(
        context,
        MaterialPageRoute(builder: (context) => CalendarPage(userID: userId)),
      ),
    );
  }

  Widget notificationsIcon() {
    return Stack(
      children: [
        IconButton(
          icon: const Icon(Icons.notifications),
          onPressed: () async {
            await Navigator.push(
              context,
              MaterialPageRoute(builder: (context) => NotificationsPage()),
            );
            // Refresh notification status after returning
            _listenForUnreadNotifications();
          },
        ),
        if (hasUnreadNotifications)
          const Positioned(
              right: 10,
              top: 10,
              child: Icon(Icons.circle, size: 10, color: Colors.red)),
      ],
    );
  }

  void _showErrorToast(String message) {
    Fluttertoast.showToast(
        msg: message,
        toastLength: Toast.LENGTH_SHORT,
        gravity: ToastGravity.BOTTOM,
        backgroundColor: Colors.red,
        textColor: Colors.white);
  }
}

// Debouncer class to prevent rapid calls
class Debouncer {
  final int milliseconds;
  Timer? _timer;

  Debouncer({required this.milliseconds});

  void run(VoidCallback action) {
    _timer?.cancel();
    _timer = Timer(Duration(milliseconds: milliseconds), action);
  }
}
