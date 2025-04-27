import 'dart:async';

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
        const Duration(seconds: 5),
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
                Text(
                  'Find by category',
                  style: theme.textTheme.bodyLarge
                      ?.copyWith(fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 10),
                Expanded(
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    children: [
                      CategoryCard(
                          label: 'Entertainment',
                          imagePath: 'assets/entertainment.png',
                          onTap: () {}),
                      CategoryCard(
                          label: 'Social',
                          imagePath: 'assets/social.png',
                          onTap: () {}),
                      CategoryCard(
                          label: 'Food',
                          imagePath: 'assets/food.png',
                          onTap: () {}),
                      CategoryCard(
                          label: 'Sports',
                          imagePath: 'assets/sport.png',
                          onTap: () {}),
                      CategoryCard(
                          label: 'Music',
                          imagePath: 'assets/music.png',
                          onTap: () {}),
                      CategoryCard(
                          label: 'Academic',
                          imagePath: 'assets/study.png',
                          onTap: () {}),
                    ],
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
                                ? AssetImage(profilePicture)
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

class CategoryCard extends StatelessWidget {
  final String label;
  final String imagePath;
  final VoidCallback onTap;

  const CategoryCard(
      {Key? key,
      required this.label,
      required this.imagePath,
      required this.onTap})
      : super(key: key);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 150,
        height: 100,
        margin: const EdgeInsets.symmetric(horizontal: 7.0),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(20.0),
          color: theme.cardColor,
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.1),
              blurRadius: 5,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(20.0),
          child: Stack(
            children: [
              Image.asset(
                imagePath,
                fit: BoxFit.cover,
                width: double.infinity,
                height: double.infinity,
              ),
              Container(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Colors.transparent,
                      Colors.black.withValues(alpha: 0.6),
                    ],
                  ),
                ),
              ),
              Center(
                child: Padding(
                  padding: const EdgeInsets.all(8.0),
                  child: Text(
                    label,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: Colors.white,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
