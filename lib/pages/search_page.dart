import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:uni_hub/clubs/club.dart';
import 'package:uni_hub/pages/profile_page.dart';
import 'package:uni_hub/clubs/club_profile_page.dart';
import 'package:uni_hub/pages/searched_profile.dart';
import '../components/user.dart';
import '../services/auth_service.dart';
import '../themes/custom_scaffold.dart';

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
  final AuthService _authService = AuthService();

  Future<void> _searchUsersAndClubs(String query) async {
    if (query.trim().isEmpty) {
      setState(() {
        _searchResults.clear();
        _showDropdown = false;
      });
      return;
    }

    print("Searching for users and clubs with query: $query");

    try {
      // Fetch user and club results
      final userFuture = _usersCollection.searchByUsername(query);
      final clubFuture = _clubsCollection.searchClubsByName(query);

      final results = await Future.wait([userFuture, clubFuture]);

      final userResults = results[0] as List<StudentUser>;
      final clubResults = results[1] as List<Club>;

      // Combine and distinguish results
      List<Map<String, dynamic>> combinedResults = [
        // Map user results to include type
        ...userResults.map((StudentUser) => {
              'userID': StudentUser.userID,
              'username': StudentUser.username,
              'profilePicture': StudentUser.profilePicture,
              'type': 'user',
            }),
        // Map club results to include type and necessary fields
        ...clubResults.map((club) => {
              'clubID': club.clubID,
              'clubName': club.clubName,
              'clubDescription': club.clubDescription,
              'createdAt': club.createdAt.toIso8601String(),
              'type': 'club',
            }),
      ];

      // Sort results by name (case-insensitive)
      combinedResults.sort((a, b) {
        String aName = a['type'] == 'user' ? a['username'] : a['clubName'];
        String bName = b['type'] == 'user' ? b['username'] : b['clubName'];
        return aName.toLowerCase().compareTo(bName.toLowerCase());
      });

      setState(() {
        _searchResults = combinedResults;
        _showDropdown = combinedResults.isNotEmpty;
      });

      print("Search results: $_searchResults");
    } catch (e) {
      print("Error during search: $e");

      // Clear results and hide dropdown in case of error
      setState(() {
        _searchResults.clear();
        _showDropdown = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return CustomScaffold(
        appBar: AppBar(title: const Text(''),),
          body: Stack(
            children: [
              Padding(
                padding: const EdgeInsets.all(16.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center, // Centers the search bar in the row
                      children: [
                        SizedBox(
                          width: 400, // Adjust the width as needed
                          child: Container(
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(30),
                              color: theme.colorScheme.surface,
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black.withOpacity(0.1),
                                  blurRadius: 10,
                                  offset: const Offset(0, 4), // Shadow position
                                ),
                              ],
                            ),
                            child: TextField(
                              controller: _searchController,
                              decoration: InputDecoration(
                                hintText: "Search...",
                                hintStyle: theme.textTheme.bodyMedium,
                                prefixIcon: IconButton(
                                  icon: const Icon(Icons.arrow_back),
                                  onPressed: () => Navigator.of(context).pop(),
                                ),
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(30),
                                  borderSide: BorderSide.none,
                                ),
                                contentPadding: EdgeInsets.zero,
                              ),
                              onChanged: (query) => _searchUsersAndClubs(query),
                            ),
                          ),
                        ),
                      ],
                    ),
                  const SizedBox(height: 20),
                  Text(
                    'Find by filter',
                    style: theme.textTheme.bodyLarge?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 10.0,
                    runSpacing: 10.0,
                    children: [
                      ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          foregroundColor: theme.colorScheme.onPrimary,
                          backgroundColor: theme.colorScheme.primary,
                          elevation: 5.0,
                        ),
                        onPressed: () {},
                        child: const Text('Today'),
                      ),
                      ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          foregroundColor: theme.colorScheme.onPrimary,
                          backgroundColor: theme.colorScheme.primary,
                          elevation: 5.0,
                        ),
                        onPressed: () {},
                        child: const Text('This week'),
                      ),
                      ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          foregroundColor: theme.colorScheme.onPrimary,
                          backgroundColor: theme.colorScheme.primary,
                          elevation: 5.0,
                        ),
                        onPressed: () {},
                        child: const Text('This month'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),
                  Text(
                    'Find by category',
                    style: theme.textTheme.bodyLarge?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Expanded(
                    child: ListView(
                      scrollDirection: Axis.horizontal,
                      children: [
                        CategoryCard(
                          label: 'Entertainment',
                          imagePath: 'assets/entertainment.png',
                          onTap: () {},
                        ),
                        CategoryCard(
                          label: 'Social',
                          imagePath: 'assets/social.png',
                          onTap: () {},
                        ),
                        CategoryCard(
                          label: 'Food',
                          imagePath: 'assets/food.png',
                          onTap: () {},
                        ),
                        CategoryCard(
                          label: 'Sports',
                          imagePath: 'assets/sport.png',
                          onTap: () {},
                        ),
                        CategoryCard(
                          label: 'Music',
                          imagePath: 'assets/music.png',
                          onTap: () {},
                        ),
                        CategoryCard(
                          label: 'Academic',
                          imagePath: 'assets/study.png',
                          onTap: () {},
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 100),
                ],
              ),
            ),
            if (_showDropdown)
              Positioned(
                  top: 75.0,
                  left: 16.0,
                  right: 16.0,
                  child: Container(
                    constraints: BoxConstraints(
                      maxHeight:
                          MediaQuery.of(context).size.height * 0.5, // Limit height
                    ),
                    decoration: BoxDecoration(
                      color: theme.colorScheme.secondary,
                      borderRadius: BorderRadius.circular(10),
                      boxShadow: [
                        BoxShadow(
                          color: theme.shadowColor.withOpacity(0.2),
                          blurRadius: 10,
                          offset: const Offset(0, 5),
                        ),
                      ],
                    ),
                    child: ListView.builder(
                      shrinkWrap: true,
                      physics:
                          const ClampingScrollPhysics(), // Prevents unwanted scroll behavior
                      itemCount: _searchResults.length,
                      itemBuilder: (context, index) {
                        final result = _searchResults[index];
                        final resultType = result['type']; // Either 'user' or 'club'

                        if (resultType == 'user') {
                          final profilePicture = result['profilePicture'] ?? '';

                          return ListTile(
                            leading: CircleAvatar(
                              backgroundImage: profilePicture.isNotEmpty
                                  ? AssetImage(profilePicture)
                                  : const AssetImage('assets/profile_avatars/av1.png')
                                      as ImageProvider,
                            ),
                            title: Text(
                              result['username'] ?? 'Unknown User',
                              style: theme.textTheme.bodyMedium,
                            ),
                            trailing: Icon(Icons.arrow_forward,
                                color: theme.iconTheme.color),
                            onTap: () {
                              final userId = result['userID'];
                              if (userId != null) {
                                if (userId ==
                                    FirebaseAuth.instance.currentUser?.uid) {
                                  // Navigate to the current user's profile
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
                                  // Create the user object using the factory method
                                  final user =
                                      StudentUser.fromFirestore(result, userId);

                                  // Navigate to another user's profile
                                  Navigator.push(
                                    context,
                                    MaterialPageRoute(
                                      builder: (context) =>
                                          SearchedProfile(user: user),
                                    ),
                                  );
                                }
                              } else {
                                // Show error if no userId is available
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(
                                    content: Text('User ID is not available'),
                                  ),
                                );
                              }
                            },
                          );
                        } else if (resultType == 'club') {
                          return ListTile(
                              leading:
                                  Icon(Icons.group, color: theme.iconTheme.color),
                              // trailing: Icon(Icons.arrow_forward,
                              //     color: theme.iconTheme.color),
                              title: Text(
                                result['clubName'] ?? 'Unknown Club',
                                style: theme.textTheme.bodyMedium,
                              ),
                              // subtitle: Text(
                              //   result['clubDescription'] ?? 'No description available',
                              //   style: theme.textTheme.bodySmall?.copyWith(
                              //     color: theme.colorScheme.onSecondary.withOpacity(0.7),
                              //   ),
                              //   maxLines: 1,
                              //   overflow: TextOverflow.ellipsis,
                              // ),
                              // trailing: Text(
                              //   "${result['memberCount'] ?? 0} members",
                              //   style: theme.textTheme.bodySmall,
                              // ),
                              onTap: () {
                                if (result['type'] == 'club') {
                                  final clubID = result['clubID'];
                                  if (clubID != null) {
                                    // Create the Club object using factory
                                    final club = Club.fromFirestore(result, clubID);
                                    // Navigate to the club profile page
                                    Navigator.push(
                                      context,
                                      MaterialPageRoute(
                                        builder: (context) =>
                                            ClubProfilePage(club: club),
                                      ),
                                    );
                                  } else {
                                    // Show error if no clubID is available
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      const SnackBar(
                                        content: Text('Club ID is not available'),
                                      ),
                                    );
                                  }
                                }
                              });
                        }
                        // Fallback for unrecognized result types
                        return const SizedBox.shrink();
                      },
                    ),
                  ))
              ]
          )
    );
  }
}
class CategoryCard extends StatelessWidget {
  final String label;
  final String imagePath;
  final VoidCallback onTap;

  const CategoryCard({
    Key? key,
    required this.label,
    required this.imagePath,
    required this.onTap,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 165,
        height: 80, // Reduced height
        margin: const EdgeInsets.symmetric(horizontal: 7.0),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(20.0),
          color: theme.cardColor,
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(20.0),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: Image.asset(
                  imagePath,
                  fit: BoxFit.fitHeight,
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(8.0),
                child: Text(
                  label,
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

