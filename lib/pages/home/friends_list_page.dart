import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:uni_hub/components/user.dart';
import 'package:uni_hub/pages/home/profile_page.dart';
import 'package:uni_hub/pages/home/searched_profile.dart';

class FriendsListPage extends StatefulWidget {
  final String userId;

  const FriendsListPage({Key? key, required this.userId}) : super(key: key);

  @override
  State<FriendsListPage> createState() => _FriendsListPageState();
}

class _FriendsListPageState extends State<FriendsListPage> {
  List<Map<String, dynamic>> _friends = [];
  bool _isLoading = true;
  String? _currentUserId = FirebaseAuth.instance.currentUser?.uid;

  @override
  void initState() {
    super.initState();
    _fetchFriends();
  }

  // Fetch the friends list and their details from Firestore
  Future<void> _fetchFriends() async {
    setState(() => _isLoading = true);
    try {
      // Fetch friendships where the user is either userId1 or userId2 and status is "accepted"
      final friendshipsSnapshot1 = await FirebaseFirestore.instance
          .collection('friendships')
          .where('userId1', isEqualTo: widget.userId)
          .where('status', isEqualTo: 'accepted')
          .get();

      final friendshipsSnapshot2 = await FirebaseFirestore.instance
          .collection('friendships')
          .where('userId2', isEqualTo: widget.userId)
          .where('status', isEqualTo: 'accepted')
          .get();

      // Combine the results and extract friend IDs
      final friendIds = <String>{};
      for (var doc in friendshipsSnapshot1.docs) {
        friendIds.add(doc.data()['userId2'] as String);
      }
      for (var doc in friendshipsSnapshot2.docs) {
        friendIds.add(doc.data()['userId1'] as String);
      }

      if (friendIds.isEmpty) {
        setState(() {
          _friends = [];
          _isLoading = false;
        });
        return;
      }

      // Fetch friend details in batches (Firestore whereIn limit is 10)
      final List<Map<String, dynamic>> friendsList = [];
      final friendIdsList = friendIds.toList();
      for (int i = 0; i < friendIdsList.length; i += 10) {
        final batchIds = friendIdsList.sublist(
            i, i + 10 > friendIdsList.length ? friendIdsList.length : i + 10);
        final usersSnapshot = await FirebaseFirestore.instance
            .collection('users')
            .where(FieldPath.documentId, whereIn: batchIds)
            .get();

        friendsList.addAll(usersSnapshot.docs.map((doc) {
          final data = doc.data();
          return {
            'userId': doc.id,
            'name': data['username'] ?? 'Unknown',
            'profilePicture': data['profilePicture'] ?? '',
          };
        }).toList());
      }

      // Sort friends by name for consistent display
      friendsList.sort((a, b) => a['name'].compareTo(b['name']));

      setState(() {
        _friends = friendsList;
        _isLoading = false;
      });
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error loading friends: $e')),
      );
      setState(() => _isLoading = false);
    }
  }

  // Navigate to the friend's profile page
  Future<void> _navigateToFriendProfile(String friendId) async {
    final friend = await StudentUsersCollection().getUserDetails(friendId);
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => _currentUserId == friendId
            ? ProfilePage(userId: friendId)
            : SearchedProfile(user: friend!),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Friends List'),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: _fetchFriends,
            tooltip: 'Refresh friends list',
          ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _friends.isEmpty
              ? const Center(child: Text('No friends found.'))
              : ListView.builder(
                  padding: const EdgeInsets.all(16.0),
                  itemCount: _friends.length,
                  itemBuilder: (context, index) {
                    final friend = _friends[index];
                    return Card(
                      elevation: 3,
                      margin: const EdgeInsets.symmetric(vertical: 8.0),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: ListTile(
                        leading: CircleAvatar(
                          radius: 24,
                          backgroundImage: friend['profilePicture'].isNotEmpty
                              ? AssetImage(friend['profilePicture'])
                              : null,
                          child: friend['profilePicture'].isEmpty
                              ? const Icon(Icons.person, size: 24)
                              : null,
                        ),
                        title: Text(
                          friend['name'],
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        trailing: const Icon(Icons.arrow_forward_ios, size: 16),
                        onTap: () => _navigateToFriendProfile(friend['userId']),
                      ),
                    );
                  },
                ),
    );
  }
}
