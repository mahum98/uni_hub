import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:uni_hub/components/club.dart';
import 'package:uni_hub/pages/profile_page.dart';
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
  final UsersCollection _usersCollection = UsersCollection();
  final ClubsCollection _clubsCollection = ClubsCollection();
  List<Map<String, dynamic>> _searchResults = [];
  bool _showDropdown = false;
  final AuthService _authService = AuthService();

  Future<void> _searchUsersAndClubs(String query) async {
    if (query.isEmpty) {
      setState(() {
        _searchResults.clear();
        _showDropdown = false;
      });
      return;
    }

    print("Searching for users and clubs with query: $query");

    // Search for users
    List<Map<String, dynamic>> userResults =
        await _usersCollection.searchByUsername(query);

    // Search for clubs
    List<Map<String, dynamic>> clubResults =
        await _clubsCollection.searchByClubName(query);

    // Combine results and add a type field to distinguish them
    List<Map<String, dynamic>> combinedResults = [
      ...userResults.map((user) => {...user, 'type': 'user'}),
      ...clubResults.map((club) => {...club, 'type': 'club'}),
    ];

    setState(() {
      _searchResults = combinedResults;
      _showDropdown = _searchResults.isNotEmpty;
    });

    print("Combined search results: $_searchResults");
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return CustomScaffold(
      body: Stack(
        children: [
          Padding(
            padding: const EdgeInsets.all(16.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TextField(
                  controller: _searchController,
                  decoration: InputDecoration(
                    hintText: "Search users...",
                    hintStyle: theme.textTheme.bodyMedium,
                    // Use theme for text
                    prefixIcon:
                        Icon(Icons.search, color: theme.iconTheme.color),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(20),
                      borderSide: BorderSide.none,
                    ),
                    fillColor: theme.colorScheme.surface,
                    filled: true,
                  ),
                  onChanged: (query) => _searchUsersAndClubs(query),
                ),
                const SizedBox(height: 10),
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
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: _searchResults.length,
                  itemBuilder: (context, index) {
                    final user = _searchResults[index];
                    final profilePicture = user['profilePicture'] ??
                        ''; // Handle null cases gracefully.

                    return ListTile(
                      leading: CircleAvatar(
                        backgroundImage: profilePicture.isNotEmpty
                            ? NetworkImage(profilePicture)
                            : const AssetImage('assets/profile_avatars/av1.png')
                                as ImageProvider,
                      ),
                      title: Text(
                        user['username'],
                        style: theme.textTheme.bodyMedium,
                      ),
                      trailing: Icon(Icons.arrow_forward,
                          color: theme.iconTheme.color),
                      onTap: () {
                        if (user['id'] != null) {
                          if (user['id'] ==
                              FirebaseAuth.instance.currentUser?.uid) {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (context) => ProfilePage(
                                    userId:
                                        FirebaseAuth.instance.currentUser!.uid),
                              ),
                            );
                          } else {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (context) =>
                                    SearchedProfile(userId: user['id']),
                              ),
                            );
                          }
                        } else {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text('User ID is not available'),
                            ),
                          );
                        }
                      },
                    );
                  },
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
        width: 150,
        height: 150,
        margin: const EdgeInsets.symmetric(horizontal: 8.0),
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
                  fit: BoxFit.cover,
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(8.0),
                child: Text(
                  label,
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
