import 'package:flutter/material.dart';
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
  List<Map<String, dynamic>> _searchResults = [];
  bool _showDropdown = false;
  final AuthService _authService = AuthService();


  Future<void> _searchUsers(String query) async {
    if (query.isEmpty) {
      setState(() {
        _searchResults.clear();
        _showDropdown = false;
      });
      return;
    }

    print("Searching for users with query: $query");
    List<Map<String, dynamic>> results =
    await _usersCollection.searchByUsername(query);
    print("Search results: $results");

    setState(() {
      _searchResults = results;
      _showDropdown = _searchResults.isNotEmpty;
    });
  }

  @override
  Widget build(BuildContext context) {
    return CustomScaffold(
      // appBar: AppBar(
      //   backgroundColor: Colors.transparent,
      //   elevation: 0,
      //   title: Padding(
      //     padding: const EdgeInsets.all(8.0),
      //
      //   ),
      // ),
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
                    prefixIcon: const Icon(Icons.search),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(20),
                      borderSide: BorderSide.none,
                    ),
                    fillColor: Colors.grey[200],
                    filled: true,
                  ),
                  onChanged: (query) => _searchUsers(query),
                ), const SizedBox(height: 10),
                const Text(
                  'Find by filter',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 10.0,
                  runSpacing: 10.0,

                  children: [
                    ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        foregroundColor: Theme
                            .of(context)
                            .colorScheme
                            .onPrimary,
                        backgroundColor: Theme
                            .of(context)
                            .colorScheme
                            .primary,
                        elevation: 5.0,
                      ),
                      onPressed: () {},
                      child: const Text('Today'),
                    ),
                    ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        foregroundColor: Theme
                            .of(context)
                            .colorScheme
                            .onPrimary,
                        backgroundColor: Theme
                            .of(context)
                            .colorScheme
                            .primary,
                        elevation: 5.0,
                      ),
                      onPressed: () {},
                      child: const Text('Tomorrow'),
                    ),
                    ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        foregroundColor: Theme
                            .of(context)
                            .colorScheme
                            .onPrimary,
                        backgroundColor: Theme
                            .of(context)
                            .colorScheme
                            .primary,
                        elevation: 5.0,
                      ),
                      onPressed: () {},
                      child: const Text('This week'),
                    ),
                    ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        foregroundColor: Theme
                            .of(context)
                            .colorScheme
                            .onPrimary,
                        backgroundColor: Theme
                            .of(context)
                            .colorScheme
                            .primary,
                        elevation: 5.0,
                      ),
                      onPressed: () {},
                      child: const Text('Next week'),

                    ),
                    ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        foregroundColor: Theme
                            .of(context)
                            .colorScheme
                            .onPrimary,
                        backgroundColor: Theme
                            .of(context)
                            .colorScheme
                            .primary,
                        elevation: 5.0,
                      ),
                      onPressed: () {},
                      child: const Text('This month'),
                    ),
                  ],
                ),
                const SizedBox(height: 20),
                const Text(
                  'Find by category',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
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
          ), if (_showDropdown)
            Positioned(
              top: 75.0,
              // Adjust based on where you want the dropdown to appear
              left: 16.0,
              right: 16.0,
              child: Container(
                decoration: BoxDecoration(
                  color: Colors.grey[200],
                  borderRadius: BorderRadius.circular(10),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.grey.withOpacity(0.2),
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
                    return ListTile(
                      leading: CircleAvatar(
                        backgroundImage: user['profilePicture'] != null
                            ? NetworkImage(user['profilePicture'])
                            : const AssetImage(
                          'assets/avatar.png',
                        ) as ImageProvider,
                      ),
                      title: Text(user['username']),
                      trailing: const Icon(Icons.arrow_forward),
                      onTap: () {
                        if (user['id'] != null) {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (context) =>
                                  SearchedProfile(userId: user['id']),
                            ),
                          );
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
}class CategoryCard extends StatelessWidget {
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
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 150,
        height: 150,
        margin: const EdgeInsets.symmetric(horizontal: 8.0),

        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(20.0),
          color: Colors.pink[100],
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
                  style: const TextStyle(
                      fontSize: 16, fontWeight: FontWeight.bold),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}