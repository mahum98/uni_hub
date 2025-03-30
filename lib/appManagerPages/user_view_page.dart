import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:shimmer/shimmer.dart';
import 'package:uni_hub/components/club.dart';
import 'package:uni_hub/components/friendship.dart';
import 'package:uni_hub/components/user.dart';

class UserViewPage extends StatefulWidget {
  final String userId;

  const UserViewPage({Key? key, required this.userId}) : super(key: key);

  @override
  State<UserViewPage> createState() => _UserViewPageState();
}

class _UserViewPageState extends State<UserViewPage> {
  String username = '';
  String email = '';
  String department = '';
  String about = '';
  int friendCount = 0;
  int clubsCount = 0;
  Timestamp? joinedDate;
  bool isLoading = true;

  final _students = StudentUsersCollection();
  final _clubs = ClubsCollection();

  @override
  void initState() {
    super.initState();
    _getUserData().whenComplete(() => setState(() => isLoading = false));
  }

  Future<void> _getUserData() async {
    try {
      int fc = await FriendshipsCollection().getFriendCount(widget.userId);
      DocumentSnapshot userDoc =
          await _students.usersCollection.doc(widget.userId).get();

      if (userDoc.exists) {
        setState(() {
          username = userDoc.get('username') ?? 'Unknown';
          email = userDoc.get('email') ?? 'Unknown';
          department = userDoc.get('department') ?? 'Unknown';
          about = userDoc.get('about') ?? 'N/A';
          friendCount = fc;
          clubsCount = userDoc['clubs'].length ?? 0;
          joinedDate = userDoc.get('joinedDate');
        });
      } else {
        print("User document does not exist.");
      }
    } catch (e) {
      print("Error fetching user data: $e");
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        elevation: 0,
        title: const Text('User Details'),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => Navigator.pop(context),
        ),
      ),
      body: Padding(
        padding: const EdgeInsets.all(16.0),
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Column(
                  children: [
                    isLoading
                        ? Shimmer.fromColors(
                            baseColor: theme.scaffoldBackgroundColor,
                            highlightColor: theme.colorScheme.primary,
                            child: Text('',
                                style: theme.textTheme.headlineMedium?.copyWith(
                                  fontWeight: FontWeight.bold,
                                )),
                          )
                        : Text(
                            username,
                            style: theme.textTheme.headlineMedium?.copyWith(
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                    const SizedBox(height: 4),
                    isLoading
                        ? Shimmer.fromColors(
                            baseColor: theme.scaffoldBackgroundColor,
                            highlightColor: theme.colorScheme.primary,
                            child: Text('',
                                style: theme.textTheme.bodyMedium?.copyWith(
                                  color: theme.colorScheme.onSurface
                                      .withValues(alpha: 0.7),
                                )),
                          )
                        : Text(
                            email,
                            style: theme.textTheme.bodyMedium?.copyWith(
                              color: theme.colorScheme.onSurface
                                  .withValues(alpha: 0.7),
                            ),
                          ),
                    const SizedBox(height: 4),
                    isLoading
                        ? Shimmer.fromColors(
                            baseColor: theme.scaffoldBackgroundColor,
                            highlightColor: theme.colorScheme.primary,
                            child: Text('',
                                style: theme.textTheme.bodyMedium?.copyWith(
                                  color: theme.colorScheme.onSurface
                                      .withValues(alpha: 0.7),
                                )),
                          )
                        : Text(
                            'Department of $department',
                            style: theme.textTheme.bodyMedium?.copyWith(
                              color: theme.colorScheme.onSurface
                                  .withValues(alpha: 0.7),
                            ),
                          ),
                  ],
                ),
              ),
              const SizedBox(height: 24),
              Text(
                'About',
                style: theme.textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 8),
              isLoading
                  ? Shimmer.fromColors(
                      baseColor: theme.scaffoldBackgroundColor,
                      highlightColor: theme.colorScheme.primary,
                      child: Container(
                        height: 80,
                        color: theme.scaffoldBackgroundColor,
                      ),
                    )
                  : Text(
                      about,
                      style: theme.textTheme.bodyMedium,
                    ),
              const SizedBox(height: 16),
              Text(
                'Friends: $friendCount',
                style: theme.textTheme.bodyLarge,
              ),
              const SizedBox(height: 16),
              _buildCardSection(
                title: 'Clubs',
                content: StreamBuilder<List<Club>>(
                  stream: _clubs.getAllClubs(widget.userId),
                  builder: (context, snapshot) {
                    if (snapshot.connectionState == ConnectionState.waiting) {
                      return const Center(child: CircularProgressIndicator());
                    }
                    if (snapshot.hasError) {
                      return Center(
                        child: Text(
                          'Failed to load clubs',
                          style: TextStyle(
                            color: theme.colorScheme.error,
                          ),
                        ),
                      );
                    }

                    if (!snapshot.hasData || snapshot.data!.isEmpty) {
                      return Center(
                        child: Text(
                          'No clubs found',
                          style: TextStyle(
                            color: theme.colorScheme.onSurface
                                .withValues(alpha: 0.7),
                          ),
                        ),
                      );
                    }

                    final clubs = snapshot.data!;

                    return ListView.builder(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      itemCount: clubs.length,
                      itemBuilder: (context, index) {
                        final club = clubs[index];
                        final clubName = club.clubName;
                        final memberCount = club.memberCount;

                        return GestureDetector(
                          onTap: () {
                            //_navigateToClubProfile(context, club);
                          },
                          child: ListTile(
                            contentPadding: EdgeInsets.all(10),
                            title: Text(
                              clubName,
                              style: TextStyle(
                                color: theme.colorScheme.onSurface,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            subtitle: Text(
                              '$memberCount members',
                              style: TextStyle(
                                color: theme.colorScheme.onSurface
                                    .withValues(alpha: 0.7),
                              ),
                            ),
                            trailing: club.clubCreatorId == widget.userId
                                ? Icon(
                                    Icons.groups_rounded,
                                    color: theme.colorScheme.primary,
                                  )
                                : null,
                          ),
                        );
                      },
                    );
                  },
                ),
              ),
              const SizedBox(height: 6),
              joinedDate != null
                  ? Text(
                      'Joined on: ${DateFormat('yyyy-MM-dd').format(joinedDate!.toDate())}',
                      style: theme.textTheme.bodyLarge,
                    )
                  : const SizedBox.shrink(),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildCardSection({
    required String title,
    required Widget content,
  }) {
    return Container(
      //padding: const EdgeInsets.all(16.0),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(5.0),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                title,
                style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                      fontWeight: FontWeight.bold,
                      color: Theme.of(context).colorScheme.onSurface,
                    ),
              ),
            ],
          ),
          const SizedBox(height: 2),
          content,
        ],
      ),
    );
  }
}
