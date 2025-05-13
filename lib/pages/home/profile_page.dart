import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:fluttertoast/fluttertoast.dart';
import 'package:shimmer/shimmer.dart';
import 'package:uni_hub/authentication/login_page.dart';
import 'package:uni_hub/components/club.dart';
import 'package:uni_hub/components/friendship.dart';
import 'package:uni_hub/components/user.dart';
import 'package:uni_hub/pages/clubs/club_profile_page.dart';
import 'package:uni_hub/pages/home/Reports_page.dart';
import 'package:uni_hub/services/auth_service.dart';
import 'package:uni_hub/themes/custom_scaffold.dart';

import 'friends_list_page.dart';

class ProfilePage extends StatefulWidget {
  final String userId;

  const ProfilePage({Key? key, required this.userId}) : super(key: key);

  @override
  State<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<ProfilePage> {
  String profilePicture = '';
  String username = '';
  String email = '';
  String department = '';
  int groupsCount = 0;
  int friendCount = 0;
  String about = '';
  List interests = [];
  final _students = StudentUsersCollection();
  final _clubs = ClubsCollection();
  final AuthService _authService = AuthService();
  bool isLoading = true;

  @override
  void initState() {
    super.initState();
    _getUserData().whenComplete(() => isLoading = false);
  }

  void _logOut() async {
    try {
      await _authService.signOut();
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (context) => LoginPage()),
      );
    } catch (e) {
      // Show error message on sign out failure
      Fluttertoast.showToast(
        msg: 'Error signing out. Please try again.',
        toastLength: Toast.LENGTH_LONG,
      );
    }
  }

  Future<void> _getUserData() async {
    try {
      //  await ClubsCollection().addClubsToUsersArray();
      int fc = await FriendshipsCollection().getFriendCount(widget.userId);
      DocumentSnapshot userDoc = await StudentUsersCollection()
          .usersCollection
          .doc(widget.userId)
          .get();
      if (userDoc.exists) {
        setState(() {
          username = userDoc.get('username') ?? 'Unknown';
          email = userDoc.get('email') ?? 'Unknown';
          department = userDoc.get('department') ?? 'Unknown';
          friendCount = fc;
          groupsCount = userDoc['clubs'].length ?? 0;
          about = userDoc.get('about') ?? 'Unknown';
          interests = userDoc.get('interests') ?? [];
          profilePicture = userDoc.get('profilePicture') ?? '';
        });
      } else {
        print("User document does not exist.");
      }
    } catch (e) {
      print("Error fetching user data: $e");
    }
  }

  Future<void> _updateAbout(String newAbout) async {
    try {
      await _students.updateUserAbout(
        userId: widget.userId,
        about: newAbout,
      );
      setState(() {
        about = newAbout;
        ;
      });
      Fluttertoast.showToast(msg: "Profile updated");
    } catch (e) {
      print("Error updating about and department: $e");
    }
  }

  Future<void> _updateInterests(List newInterests) async {
    try {
      await _students.updateInterests(
        userId: widget.userId,
        interests: newInterests,
      );
      setState(() {
        interests = newInterests;
      });
      Fluttertoast.showToast(msg: "Interests updated successfully");
    } catch (e) {
      print("Error updating interests: $e");
    }
  }

  Future<void> _updatePfp(String newPfp) async {
    try {
      await _students.updatePfp(widget.userId, newPfp);
      setState(() {
        profilePicture = newPfp;
        ;
      });
      Fluttertoast.showToast(msg: "Avatar updated");
    } catch (e) {
      print("Error updating profile: $e");
    }
  }

  Future<void> _editAboutDialog() async {
    final TextEditingController aboutController =
        TextEditingController(text: about);
    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: Text("Edit Profile"),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: aboutController,
                maxLines: null,
                maxLength: 100,
                decoration: InputDecoration(labelText: "About"),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: Text("Cancel"),
            ),
            TextButton(
              onPressed: () async {
                await _updateAbout(aboutController.text);
                Navigator.of(context).pop();
              },
              child: Text("Save"),
            ),
          ],
        );
      },
    );
  }

  void _navigateToClubProfile(BuildContext context, Club club) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => ClubProfilePage(club: club),
      ),
    );
  }

  Future<void> _editInterestsDialog() async {
    showDialog(
      context: context,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setState) {
            return AlertDialog(
              title: Text("Select Interests"),
              content: SizedBox(
                height: 300,
                child: SingleChildScrollView(
                  child: Column(
                    children: Data.availableInterests.map((interest) {
                      final isSelected = interests.contains(interest);
                      return CheckboxListTile(
                        value: isSelected,
                        title: Text(interest),
                        onChanged: (bool? selected) {
                          setState(() {
                            if (selected == true) {
                              interests.add(interest);
                            } else {
                              interests.remove(interest);
                            }
                          });
                        },
                      );
                    }).toList(),
                  ),
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: Text("Cancel"),
                ),
                TextButton(
                  onPressed: () async {
                    await _updateInterests(interests);
                    Navigator.of(context).pop();
                  },
                  child: Text("Done"),
                ),
              ],
            );
          },
        );
      },
    );
  }

  Future<void> _pickImageDialog() async {
    showDialog(
      context: context,
      builder: (context) {
        return Dialog(
          shape: RoundedRectangleBorder(
            borderRadius:
                BorderRadius.circular(15), // Rounded corners for dialog
          ),
          child: Padding(
            padding: const EdgeInsets.all(20.0),
            child: SizedBox(
              height: 300, // Set a fixed height for the dialog content
              child: SingleChildScrollView(
                child: SizedBox(
                  height: 300,
                  child: GridView.builder(
                    gridDelegate:
                        const SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 3,
                      crossAxisSpacing: 10,
                      mainAxisSpacing: 20,
                    ),
                    itemCount: 6,
                    itemBuilder: (context, index) {
                      final avatarPath =
                          "assets/profile_avatars/av${index + 1}.png";
                      return GestureDetector(
                        onTap: () async {
                          await _updatePfp(avatarPath);
                          Navigator.of(context).pop();
                        },
                        child: CircleAvatar(
                          radius: 60,
                          backgroundImage: AssetImage(avatarPath),
                        ),
                      );
                    },
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  void _navigateToRequests() {
    // Navigator.push(
    //context,
    // MaterialPageRoute(
    //   builder: (context) => RequestScreen(userId: currentUserId),
    //),
    //);
  }

  void _navigateToReports() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => ReportsPage(userId: widget.userId),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return CustomScaffold(
      appBar: AppBar(
          elevation: 0,
          title: Text(
            "My Profile",
            style: const TextStyle(fontWeight: FontWeight.bold),
          ),
          leading: IconButton(
            icon: const Icon(Icons.arrow_back),
            onPressed: () => Navigator.pop(context),
          ),
          actions: [
            PopupMenuButton<String>(
              icon: const Icon(Icons.menu), // Dropdown icon
              onSelected: (String value) {
                switch (value) {
                  // case 'my_requests':
                  //   _navigateToRequests();
                  //   break;
                  case 'my_reports':
                    _navigateToReports();
                    break;
                  case 'logout':
                    _logOut();
                    break;
                }
              },
              itemBuilder: (BuildContext context) => <PopupMenuEntry<String>>[
                // const PopupMenuItem<String>(
                //   value: 'my_requests',
                //   child: ListTile(
                //     leading: Icon(Icons.request_page),
                //     title: Text('My Requests'),
                //   ),
                // ),
                const PopupMenuItem<String>(
                  value: 'my_reports',
                  child: ListTile(
                    leading: Icon(Icons.report),
                    title: Text('My Reports'),
                  ),
                ),
                const PopupMenuItem<String>(
                  value: 'logout',
                  child: ListTile(
                    leading: Icon(Icons.logout),
                    title: Text('Logout'),
                  ),
                ),
              ],
            )
          ]),
      body: Padding(
        padding: const EdgeInsets.all(16.0),
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Profile Picture
              Center(
                child: Stack(
                  alignment: Alignment.bottomRight,
                  children: [
                    isLoading
                        ? Shimmer.fromColors(
                            baseColor: theme.scaffoldBackgroundColor,
                            highlightColor: theme.colorScheme.primary,
                            child: Center(
                              child: CircleAvatar(
                                radius:
                                    MediaQuery.of(context).size.width * 0.20,
                                backgroundColor: theme.colorScheme.secondary,
                              ),
                            ),
                          )
                        : CircleAvatar(
                            radius: MediaQuery.of(context).size.width * 0.20,
                            backgroundImage:
                                AssetImage(profilePicture) as ImageProvider,
                          ),
                    isLoading
                        ? Shimmer.fromColors(
                            baseColor: theme.scaffoldBackgroundColor,
                            highlightColor: theme.colorScheme.primary,
                            child: Container(),
                          )
                        : GestureDetector(
                            onTap: _pickImageDialog,
                            child: CircleAvatar(
                              radius: 20,
                              backgroundColor: theme.colorScheme.primary,
                              child: Icon(
                                Icons.edit,
                                color: theme.colorScheme.onPrimary,
                                size: 16,
                              ),
                            ),
                          ),
                  ],
                ),
              ),
              const SizedBox(height: 20),

              // User Information
              Center(
                child: Column(
                  children: [
                    isLoading
                        ? Shimmer.fromColors(
                            baseColor: theme.scaffoldBackgroundColor,
                            highlightColor: theme.colorScheme.primary,
                            child: Text(
                              '',
                              style: theme.textTheme.headlineMedium?.copyWith(
                                fontWeight: FontWeight.bold,
                                color: theme.colorScheme.onSurface,
                              ),
                            ),
                          )
                        : Text(
                            username,
                            style: theme.textTheme.headlineMedium?.copyWith(
                              fontWeight: FontWeight.bold,
                              color: theme.colorScheme.onSurface,
                            ),
                          ),
                    const SizedBox(height: 4),
                    isLoading
                        ? Shimmer.fromColors(
                            baseColor: theme.scaffoldBackgroundColor,
                            highlightColor: theme.colorScheme.primary,
                            child: Text(
                              '',
                              style: theme.textTheme.bodyMedium?.copyWith(
                                color: theme.colorScheme.onSurface
                                    .withValues(alpha: 0.7),
                              ),
                            ))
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
                            child: Text(
                              '',
                              style: theme.textTheme.bodyMedium?.copyWith(
                                color: theme.colorScheme.onSurface
                                    .withValues(alpha: 0.7),
                              ),
                            ))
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
              // Statistics
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  _buildStatItem(context, Icons.group, '$groupsCount Groups'),
                  GestureDetector(
                    onTap: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (context) =>
                              FriendsListPage(userId: widget.userId),
                        ),
                      );
                    },
                    child: _buildStatItem(context, Icons.sentiment_satisfied,
                        '$friendCount Friends'),
                  ),
                ],
              ),
              const SizedBox(height: 24),
              isLoading
                  ? Shimmer.fromColors(
                      baseColor: theme.scaffoldBackgroundColor,
                      highlightColor: theme.colorScheme.primary,
                      child: Container(
                          padding: const EdgeInsets.all(16.0),
                          height: 100,
                          decoration: BoxDecoration(
                              color: Theme.of(context).colorScheme.surface,
                              borderRadius: BorderRadius.circular(16.0),
                              boxShadow: [
                                BoxShadow(
                                  color: Theme.of(context)
                                      .shadowColor
                                      .withValues(alpha: 0.1),
                                  spreadRadius: 2,
                                  blurRadius: 8,
                                  offset: const Offset(0, 4),
                                )
                              ])))
                  :
                  // About Section
                  _buildCardSection(
                      title: 'About',
                      content: Text(
                        about,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: theme.colorScheme.onSurface,
                        ),
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                      ),
                      onEdit: _editAboutDialog,
                    ),
              const SizedBox(height: 16),
              isLoading
                  ? Shimmer.fromColors(
                      baseColor: theme.scaffoldBackgroundColor,
                      highlightColor: theme.colorScheme.primary,
                      child: Container(
                          padding: const EdgeInsets.all(16.0),
                          height: 100,
                          decoration: BoxDecoration(
                              color: Theme.of(context).colorScheme.surface,
                              borderRadius: BorderRadius.circular(16.0),
                              boxShadow: [
                                BoxShadow(
                                  color: Theme.of(context)
                                      .shadowColor
                                      .withValues(alpha: 0.1),
                                  spreadRadius: 2,
                                  blurRadius: 8,
                                  offset: const Offset(0, 4),
                                )
                              ])))
                  :
                  // Interests Section
                  _buildCardSection(
                      title: 'Interests',
                      content: Wrap(
                        spacing: 8.0,
                        runSpacing:
                            8.0, // To add vertical spacing between rows of chips
                        children: interests.map((interest) {
                          return Chip(
                            padding: EdgeInsets.symmetric(
                                horizontal: 8.0,
                                vertical: 4.0), // Adjust padding
                            label: Text(interest),
                            backgroundColor: theme.colorScheme.primary,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(16.0),
                            ),
                          );
                        }).toList(),
                      ),
                      onEdit: _editInterestsDialog,
                    ),

              const SizedBox(height: 16),
              isLoading
                  ? Shimmer.fromColors(
                      baseColor: theme.scaffoldBackgroundColor,
                      highlightColor: theme.colorScheme.primary,
                      child: Container(
                          padding: const EdgeInsets.all(16.0),
                          height: 100,
                          decoration: BoxDecoration(
                              color: Theme.of(context).colorScheme.surface,
                              borderRadius: BorderRadius.circular(16.0),
                              boxShadow: [
                                BoxShadow(
                                  color: Theme.of(context)
                                      .shadowColor
                                      .withValues(alpha: 0.1),
                                  spreadRadius: 2,
                                  blurRadius: 8,
                                  offset: const Offset(0, 4),
                                )
                              ])))
                  :
                  // Clubs Section
                  _buildCardSection(
                      title: 'Clubs',
                      content: StreamBuilder<List<Club>>(
                        stream: _clubs.getAllClubs(widget.userId),
                        builder: (context, snapshot) {
                          if (snapshot.connectionState ==
                              ConnectionState.waiting) {
                            return const Center(
                                child: CircularProgressIndicator());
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
                                    color: theme.colorScheme.onSurface),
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
                                  club.status != 'pending'
                                      ? _navigateToClubProfile(context, club)
                                      : Fluttertoast.showToast(
                                          msg: 'this club is pending approval');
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
                                      : null, // No arrow icon needed
                                ),
                              );
                            },
                          );
                        },
                      ),
                    ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildStatItem(BuildContext context, IconData icon, String label) {
    final theme = Theme.of(context);
    return Column(
      children: [
        Icon(
          icon,
          color: theme.colorScheme.primary,
          size: 30,
        ),
        const SizedBox(height: 4),
        Text(
          label,
          style: theme.textTheme.bodyLarge?.copyWith(
            color: theme.colorScheme.onSurface,
          ),
        ),
      ],
    );
  }

  Widget _buildCardSection({
    required String title,
    required Widget content,
    VoidCallback? onEdit,
  }) {
    return Container(
      padding: const EdgeInsets.all(16.0),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        borderRadius: BorderRadius.circular(16.0),
        boxShadow: [
          BoxShadow(
            color: Theme.of(context).shadowColor.withValues(alpha: 0.1),
            spreadRadius: 2,
            blurRadius: 8,
            offset: const Offset(0, 4),
          ),
        ],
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
              if (onEdit != null)
                IconButton(
                  icon: Icon(
                    Icons.edit,
                    color: Theme.of(context).colorScheme.primary,
                  ),
                  onPressed: onEdit,
                ),
            ],
          ),
          const SizedBox(height: 8),
          content,
        ],
      ),
    );
  }
}
