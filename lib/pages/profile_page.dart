import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:uni_hub/components/user.dart';
import 'package:uni_hub/themes/custom_scaffold.dart';

class ProfilePage extends StatefulWidget {
  final String userId;

  const ProfilePage({Key? key, required this.userId}) : super(key: key);

  @override
  State<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<ProfilePage> {
  File? selectedImage;
  String profilePicture = '';
  String username = '';
  String email = '';
  String department = '';
  int groupsCount = 1;
  int friendCount = 0;
  String about = '';
  List interests = [];
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final UsersCollection _userService = UsersCollection();

  @override
  void initState() {
    super.initState();
    _getUserData();
  }

  Future<void> _getUserData() async {
    try {
      DocumentSnapshot userDoc =
      await _firestore.collection('users').doc(widget.userId).get();
      if (userDoc.exists) {
        setState(() {
          username = userDoc.get('username') ?? 'Unknown';
          email = userDoc.get('email') ?? 'Unknown';
          department = userDoc.get('department') ?? 'Unknown';
          friendCount = userDoc.get('friendCount') ?? 0;
          about = userDoc.get('about') ?? 'Unknown';
          interests = userDoc.get('interests') ?? [];
          profilePicture = userDoc.get('profilePicture') ?? 'assets/avatar.png';
        });
      } else {
        print("User document does not exist.");
      }
    } catch (e) {
      print("Error fetching user data: $e");
    }
  }

  Future<void> _pickImage() async {
    final picker = ImagePicker();
    final pickedFile = await picker.pickImage(source: ImageSource.gallery);
    if (pickedFile != null) {
      setState(() {
        selectedImage = File(pickedFile.path);
      });
      await _updateProfilePicture();
    }
  }

  Future<void> _updateProfilePicture() async {
    if (selectedImage != null) {
      try {
        // Upload image to Firebase Storage
        String downloadUrl =
        await _userService.uploadProfilePicture(selectedImage!);

        // Update profile picture URL in Firestore
        await _userService.updateUserProfile(widget.userId, downloadUrl);

        // Update state with the new profile picture URL
        setState(() {
          profilePicture = downloadUrl;
        });

        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text("Profile picture updated successfully")),
        );
      } catch (e) {
        print("Error updating profile picture: $e");
      }
    }
  }

  Future<void> _updateAboutAndDepartment(String newAbout,
      String newDepartment) async {
    try {
      await _userService.updateUserAboutAndDepartment(
        userId: widget.userId,
        about: newAbout,
        department: newDepartment,
      );
      setState(() {
        about = newAbout;
        department = newDepartment;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("Profile updated successfully")),
      );
    } catch (e) {
      print("Error updating about and department: $e");
    }
  }

  Future<void> _updateInterests(List newInterests) async {
    try {
      await _userService.updateInterests(
        userId: widget.userId,
        interests: newInterests,
      );
      setState(() {
        interests = newInterests;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("Interests updated successfully")),
      );
    } catch (e) {
      print("Error updating interests: $e");
    }
  }

  Future<void> _editAboutDialog() async {
    final TextEditingController aboutController =
    TextEditingController(text: about);
    final TextEditingController departmentController =
    TextEditingController(text: department);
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
              TextField(
                controller: departmentController,
                maxLength: 20,
                decoration: InputDecoration(labelText: "Department"),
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
                await _updateAboutAndDepartment(
                    aboutController.text, departmentController.text);
                Navigator.of(context).pop();
              },
              child: Text("Save"),
            ),
          ],
        );
      },
    );
  }

  List availableInterests = [
    'Sports',
    'Music',
    'Photography',
    'Tech',
    'Art',
    'Gaming',
    'Travel',
    'Reading'
  ];

  Future<void> _editInterests() async {
    showDialog(
      context: context,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setState) {
            return AlertDialog(
              title: Text("Select Interests"),
              content: SizedBox(
                height: 300, //height for scrollable area
                child: SingleChildScrollView(
                  child: Column(
                    children: availableInterests.map((interest) {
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
      ),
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
                    CircleAvatar(
                      radius: MediaQuery
                          .of(context)
                          .size
                          .width * 0.20,
                      backgroundColor: theme.colorScheme.surface,
                      child: CircleAvatar(
                        radius: MediaQuery
                            .of(context)
                            .size
                            .width * 0.195,
                        backgroundImage: selectedImage != null
                            ? FileImage(selectedImage!)
                            : const AssetImage('assets/avatar.png')
                        as ImageProvider,
                      ),
                    ),
                    GestureDetector(
                      onTap: _pickImage,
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
                    Text(
                      username,
                      style: theme.textTheme.headlineMedium?.copyWith(
                        fontWeight: FontWeight.bold,
                        color: theme.colorScheme.onSurface,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      email,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: theme.colorScheme.onSurface.withOpacity(0.7),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Department of $department',
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: theme.colorScheme.onSurface.withOpacity(0.7),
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
                  _buildStatItem(context, Icons.sentiment_satisfied,
                      '$friendCount Friends'),
                ],
              ),
              const SizedBox(height: 24),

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

              // Interests Section
              _buildCardSection(
                title: 'Interests',
                content: Wrap(
                  spacing: 8.0,
                  runSpacing: 8.0, // To add vertical spacing between rows of chips
                  children: interests.map((interest) {
                    return Chip(
                      padding: EdgeInsets.symmetric(horizontal: 8.0, vertical: 4.0), // Adjust padding
                      label: Text(
                        interest,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: theme.colorScheme.onPrimary,
                        ),
                      ),
                      backgroundColor: theme.colorScheme.primary,
                      shape: RoundedRectangleBorder( // Rounded corners
                        borderRadius: BorderRadius.circular(16.0),
                      ),
                    );
                  }).toList(),
                ),
                onEdit: _editInterests,
              ),

              const SizedBox(height: 16),

              // Clubs Section
              _buildCardSection(
                title: 'Clubs',
                content: ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(
                    'Tennis Club',
                    style: TextStyle(
                      color: theme.colorScheme.onSurface,
                    ),
                  ),
                  subtitle: Text(
                    'Sports Department',
                    style: TextStyle(
                      color: theme.colorScheme.onSurface.withOpacity(0.7),
                    ),
                  ),
                  trailing: Icon(
                    Icons.shield_outlined,
                    color: theme.colorScheme.primary,
                  ),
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
        color: Theme
            .of(context)
            .colorScheme
            .surface,
        borderRadius: BorderRadius.circular(16.0),
        boxShadow: [
          BoxShadow(
            color: Theme
                .of(context)
                .shadowColor
                .withOpacity(0.1),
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
                style: Theme
                    .of(context)
                    .textTheme
                    .bodyLarge
                    ?.copyWith(
                  fontWeight: FontWeight.bold,
                  color: Theme
                      .of(context)
                      .colorScheme
                      .onSurface,
                ),
              ),
              if (onEdit != null)
                IconButton(
                  icon: Icon(
                    Icons.edit,
                    color: Theme
                        .of(context)
                        .colorScheme
                        .primary,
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