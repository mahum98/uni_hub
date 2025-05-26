import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:fluttertoast/fluttertoast.dart';
import 'package:uni_hub/components/club.dart';
import 'package:uni_hub/pages/clubs/club_profile_page.dart';
import 'package:uni_hub/pages/home/profile_page.dart';
import 'package:uni_hub/pages/home/searched_profile.dart';

import '../../components/user.dart';
import '../../themes/custom_scaffold.dart';

class SearchPage extends StatefulWidget {
  const SearchPage({Key? key}) : super(key: key);

  @override
  State<SearchPage> createState() => _SearchPageState();
}

class _SearchPageState extends State<SearchPage> {
  final TextEditingController _searchController = TextEditingController();
  final StudentUsersCollection _usersCollection = StudentUsersCollection();
  final ClubsCollection _clubsCollection = ClubsCollection();
  List<Map<String, dynamic>> _searchResults = [];
  bool _showDropdown = false;
  bool _isLoading = false;
  String? _lastQuery;
  Timer? _debounceTimer;
  List<StudentUser> _popularPeople = [];
  List<Club> _popularClubs = [];

  @override
  void initState() {
    super.initState();
    _fetchPopularPeople();
    _fetchPopularClubs();
  }

  @override
  void dispose() {
    _searchController.dispose();
    _debounceTimer?.cancel();
    super.dispose();
  }

  void _debouncedSearch(String query) {
    _debounceTimer?.cancel();
    _debounceTimer = Timer(const Duration(milliseconds: 300), () {
      _searchUsersAndClubs(query);
    });
  }

  Future<void> _searchUsersAndClubs(String query) async {
    query = query.trim().toLowerCase();
    if (query.isEmpty || _lastQuery == query) {
      setState(() {
        _searchResults.clear();
        _showDropdown = false;
        _isLoading = false;
      });
      return;
    }

    _lastQuery = query;
    setState(() {
      _isLoading = true;
      _showDropdown = false;
    });

    try {
      final userFuture = _usersCollection.searchByUsername(query);
      final clubFuture = _clubsCollection.searchClubsByName(query);

      final results = await Future.wait([userFuture, clubFuture]).timeout(
        const Duration(seconds: 10),
        onTimeout: () {
          Fluttertoast.showToast(msg: "Search timed out.");
          return [[], []];
        },
      );

      final userResults = results[0] as List<StudentUser>;
      final clubResults = results[1] as List<Club>;

      List<Map<String, dynamic>> combinedResults = [
        ...userResults.map((user) => user.toFirestore()),
        ...clubResults
            .map((club) => {'clubID': club.clubID, ...club.toFirestore()}),
      ];

      combinedResults.sort((a, b) {
        String aName = a['userID'] != null ? a['username'] : a['clubName'];
        String bName = b['userID'] != null ? b['username'] : b['clubName'];
        return aName.toLowerCase().compareTo(bName.toLowerCase());
      });

      setState(() {
        _searchResults = combinedResults;
        _showDropdown = combinedResults.isNotEmpty;
        _isLoading = false;
      });
    } catch (e) {
      Fluttertoast.showToast(msg: "Error: $e");
      setState(() {
        _searchResults.clear();
        _showDropdown = false;
        _isLoading = false;
      });
    }
  }

  Future<void> _fetchPopularPeople() async {
    try {
      final usersSnapshot = await FirebaseFirestore.instance
          .collection('users')
          .orderBy('popularityScore', descending: true)
          .limit(10)
          .get();
      print('Fetched ${usersSnapshot.docs.length} popular users');

      final popularPeople = <StudentUser>[];
      for (var userDoc in usersSnapshot.docs) {
        final userId = userDoc.id;
        final userData = userDoc.data();
        print('User: $userId, Data: $userData');
        try {
          final user = StudentUser.fromFirestore(userData, userId);
          popularPeople.add(user);
        } catch (e) {
          print('Error processing user $userId: $e');
          continue;
        }
      }

      setState(() {
        _popularPeople = popularPeople;
        print(
            'Popular people (ordered): ${_popularPeople.map((u) => "${u.username} (Score: ${u.popularityScore}, FriendCount: ${u.friendCount})").toList()}');
      });
    } catch (e) {
      print('Error fetching popular people: $e');
      Fluttertoast.showToast(
        msg: "Error fetching popular people",
        toastLength: Toast.LENGTH_SHORT,
        gravity: ToastGravity.BOTTOM,
        backgroundColor: Colors.red,
        textColor: Colors.white,
      );
    }
  }

  Future<void> _fetchPopularClubs() async {
    try {
      final clubsSnapshot = await FirebaseFirestore.instance
          .collection('clubs')
          .where('status', isEqualTo: 'active')
          .get();
      List<Map<String, dynamic>> clubScores = [];

      for (var clubDoc in clubsSnapshot.docs) {
        final clubId = clubDoc.id;
        final clubData = clubDoc.data();

        // Count members
        final membersSnapshot = await FirebaseFirestore.instance
            .collection('clubs')
            .doc(clubId)
            .collection('members')
            .get();
        final memberCount = membersSnapshot.docs.length;

        // Count events
        final eventsSnapshot = await FirebaseFirestore.instance
            .collection('events')
            .where('clubID', isEqualTo: clubId)
            .where('happened', isEqualTo: false)
            .get();
        final eventCount = eventsSnapshot.docs.length;

        // Count total event registrations
        int registrationCount = 0;
        for (var eventDoc in eventsSnapshot.docs) {
          final engagementsSnapshot = await FirebaseFirestore.instance
              .collection('events')
              .doc(eventDoc.id)
              .collection('engagements')
              .get();
          registrationCount += engagementsSnapshot.docs.length;
        }

        // Calculate a popularity score
        final score = (memberCount * 2) + eventCount + registrationCount;
        clubScores.add({
          'club': Club.fromFirestore(clubData, clubId),
          'score': score,
        });
      }

      // Sort by score and limit to top 10
      clubScores.sort((a, b) => b['score'].compareTo(a['score']));
      setState(() {
        _popularClubs =
            clubScores.take(10).map((e) => e['club'] as Club).toList();
      });
    } catch (e) {
      print('Error fetching popular clubs: $e');
      Fluttertoast.showToast(
        msg: "Error fetching popular clubs",
        toastLength: Toast.LENGTH_SHORT,
        gravity: ToastGravity.BOTTOM,
        backgroundColor: Colors.red,
        textColor: Colors.white,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return CustomScaffold(
      appBar: AppBar(title: const Text('')),
      body: Stack(
        children: [
          Padding(
            padding: const EdgeInsets.all(16.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    SizedBox(
                      width: MediaQuery.of(context).size.width * 0.85,
                      child: Container(
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(30),
                          color: theme.colorScheme.surface,
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.1),
                              blurRadius: 10,
                              offset: const Offset(0, 4),
                            ),
                          ],
                        ),
                        child: TextField(
                          controller: _searchController,
                          autofocus: true,
                          decoration: InputDecoration(
                            hintText: "Search users or clubs...",
                            hintStyle: theme.textTheme.bodyMedium?.copyWith(
                              color: theme.colorScheme.onSurface
                                  .withValues(alpha: 0.5),
                            ),
                            prefixIcon: IconButton(
                              icon: const Icon(Icons.arrow_back),
                              onPressed: () => Navigator.of(context).pop(),
                            ),
                            suffixIcon: _searchController.text.isNotEmpty
                                ? IconButton(
                                    icon: const Icon(Icons.clear),
                                    onPressed: () {
                                      _searchController.clear();
                                      _debouncedSearch('');
                                    },
                                  )
                                : null,
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(30),
                              borderSide: BorderSide.none,
                            ),
                            contentPadding:
                                const EdgeInsets.symmetric(vertical: 15),
                          ),
                          onChanged: _debouncedSearch,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 20),
                // Popular People Section
                Text(
                  'Popular People',
                  style: theme.textTheme.bodyLarge
                      ?.copyWith(fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 10),
                SizedBox(
                  height: 120,
                  child: _popularPeople.isEmpty
                      ? const Center(child: Text("No popular people found"))
                      : ListView.builder(
                          scrollDirection: Axis.horizontal,
                          itemCount: _popularPeople.length,
                          itemBuilder: (context, index) {
                            final user = _popularPeople[index];
                            return Container(
                              width: 100,
                              margin: const EdgeInsets.symmetric(horizontal: 8),
                              child: GestureDetector(
                                onTap: () {
                                  if (user.userID ==
                                      FirebaseAuth.instance.currentUser?.uid) {
                                    Navigator.push(
                                      context,
                                      MaterialPageRoute(
                                        builder: (context) => ProfilePage(
                                          userId: FirebaseAuth
                                              .instance.currentUser!.uid,
                                        ),
                                      ),
                                    );
                                  } else {
                                    Navigator.push(
                                      context,
                                      MaterialPageRoute(
                                        builder: (context) =>
                                            SearchedProfile(user: user),
                                      ),
                                    );
                                  }
                                },
                                child: Column(
                                  children: [
                                    CircleAvatar(
                                      radius: 40,
                                      backgroundImage: user
                                              .profilePicture.isNotEmpty
                                          ? NetworkImage(user.profilePicture)
                                          : const AssetImage(
                                                  'assets/profile_avatars/av1.png')
                                              as ImageProvider,
                                    ),
                                    const SizedBox(height: 8),
                                    Text(
                                      user.username,
                                      style: theme.textTheme.bodySmall,
                                      textAlign: TextAlign.center,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ],
                                ),
                              ),
                            );
                          },
                        ),
                ),
                const SizedBox(height: 20),
                // Popular Clubs Section
                Text(
                  'Popular Clubs',
                  style: theme.textTheme.bodyLarge
                      ?.copyWith(fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 10),
                SizedBox(
                  height: 120,
                  child: _popularClubs.isEmpty
                      ? const Center(child: Text("No popular clubs found"))
                      : ListView.builder(
                          scrollDirection: Axis.horizontal,
                          itemCount: _popularClubs.length,
                          itemBuilder: (context, index) {
                            final club = _popularClubs[index];
                            return Container(
                              width: 100,
                              margin: const EdgeInsets.symmetric(horizontal: 8),
                              child: GestureDetector(
                                onTap: () {
                                  club.status == 'active'
                                      ? Navigator.push(
                                          context,
                                          MaterialPageRoute(
                                            builder: (context) =>
                                                ClubProfilePage(club: club),
                                          ),
                                        )
                                      : Fluttertoast.showToast(
                                          msg: 'This club is pending approval',
                                          toastLength: Toast.LENGTH_SHORT,
                                          gravity: ToastGravity.BOTTOM,
                                          backgroundColor: Colors.red,
                                          textColor: Colors.white,
                                        );
                                },
                                child: Column(
                                  children: [
                                    CircleAvatar(
                                      radius: 40,
                                      backgroundImage:
                                          club.clubImageUrl.isNotEmpty
                                              ? NetworkImage(club.clubImageUrl)
                                              : const AssetImage(
                                                      'assets/club_default.png')
                                                  as ImageProvider,
                                    ),
                                    const SizedBox(height: 8),
                                    Text(
                                      club.clubName,
                                      style: theme.textTheme.bodySmall,
                                      textAlign: TextAlign.center,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ],
                                ),
                              ),
                            );
                          },
                        ),
                ),
                const SizedBox(height: 100),
              ],
            ),
          ),
          if (_isLoading)
            Positioned(
              top: 75.0,
              left: 16.0,
              right: 16.0,
              child: Container(
                padding: const EdgeInsets.all(16.0),
                decoration: BoxDecoration(
                  color: theme.colorScheme.secondary,
                  borderRadius: BorderRadius.circular(10),
                  boxShadow: [
                    BoxShadow(
                      color: theme.shadowColor.withValues(alpha: 0.2),
                      blurRadius: 10,
                      offset: const Offset(0, 5),
                    ),
                  ],
                ),
                child: const Center(child: CircularProgressIndicator()),
              ),
            ),
          if (_showDropdown && !_isLoading)
            Positioned(
              top: 75.0,
              left: 16.0,
              right: 16.0,
              child: Material(
                elevation: 5,
                borderRadius: BorderRadius.circular(10),
                child: Container(
                  constraints: BoxConstraints(
                    maxHeight: MediaQuery.of(context).size.height * 0.5,
                  ),
                  decoration: BoxDecoration(
                    color: theme.colorScheme.secondary,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: ListView.builder(
                    shrinkWrap: true,
                    physics: const ClampingScrollPhysics(),
                    padding: const EdgeInsets.symmetric(vertical: 8.0),
                    itemCount: _searchResults.length,
                    itemBuilder: (context, index) {
                      final result = _searchResults[index];
                      if (result['userID'] != null) {
                        final profilePicture = result['profilePicture'] ?? '';
                        return ListTile(
                          contentPadding: const EdgeInsets.symmetric(
                              horizontal: 16.0, vertical: 4.0),
                          leading: CircleAvatar(
                            backgroundImage: profilePicture.isNotEmpty
                                ? NetworkImage(profilePicture)
                                : const AssetImage(
                                        'assets/profile_avatars/av1.png')
                                    as ImageProvider,
                            radius: 20,
                          ),
                          title: Text(
                            result['username'] ?? 'Unknown User',
                            style: theme.textTheme.bodyMedium,
                          ),
                          trailing: Icon(Icons.arrow_forward,
                              color: theme.iconTheme.color, size: 20),
                          onTap: () {
                            final String userId = result['userID'];
                            if (userId ==
                                FirebaseAuth.instance.currentUser?.uid) {
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (context) => ProfilePage(
                                    userId:
                                        FirebaseAuth.instance.currentUser!.uid,
                                  ),
                                ),
                              );
                            } else {
                              final user =
                                  StudentUser.fromFirestore(result, userId);
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (context) =>
                                      SearchedProfile(user: user),
                                ),
                              );
                            }
                          },
                        );
                      } else if (result['clubID'] != null) {
                        return ListTile(
                          contentPadding: const EdgeInsets.symmetric(
                              horizontal: 16.0, vertical: 4.0),
                          leading:
                              Icon(Icons.group, color: theme.iconTheme.color),
                          title: Text(
                            result['clubName'] ?? 'Unknown Club',
                            style: theme.textTheme.bodyMedium,
                          ),
                          onTap: () {
                            final clubID = result['clubID'];
                            final club = Club.fromFirestore(result, clubID);
                            club.status == 'active'
                                ? Navigator.push(
                                    context,
                                    MaterialPageRoute(
                                      builder: (context) =>
                                          ClubProfilePage(club: club),
                                    ),
                                  )
                                : Fluttertoast.showToast(
                                    msg: 'This club is pending approval');
                          },
                        );
                      }
                      return const SizedBox.shrink();
                    },
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
