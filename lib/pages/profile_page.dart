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

  Future<void> _updateAboutAndDepartment(
      String newAbout, String newDepartment) async {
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
                decoration: InputDecoration(labelText: "About"),
              ),
              TextField(
                controller: departmentController,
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
                height: 300, // Set height for scrollable area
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
    return CustomScaffold(
      appBar: AppBar(
        elevation: 0,
        title: Text(
          username,
          style: TextStyle(fontWeight: FontWeight.bold),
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
              Center(
                child: Stack(
                  alignment: Alignment.bottomRight,
                  children: [
                    CircleAvatar(
                      radius: MediaQuery.of(context).size.width * 0.20,
                      backgroundColor:
                          Theme.of(context).colorScheme.onSecondary,
                      child: CircleAvatar(
                        radius: MediaQuery.of(context).size.width * 0.195,
                        backgroundImage: selectedImage != null
                            ? FileImage(selectedImage!)
                            : const AssetImage('assets/avatar.png')
                                as ImageProvider,
                      ),
                    ),
                    Positioned(
                      child: GestureDetector(
                        onTap: _pickImage,
                        child: CircleAvatar(
                          radius: 20,
                          backgroundColor: Colors.deepPurpleAccent[100],
                          child: const Icon(Icons.edit,
                              color: Colors.white, size: 16),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),
              Center(
                child: Column(
                  children: [
                    Text(username,
                        style: TextStyle(
                            fontSize: 24,
                            fontWeight: FontWeight.bold,
                            color: Colors.grey[800])),
                    const SizedBox(height: 4),
                    Text(email,
                        style:
                            TextStyle(fontSize: 16, color: Colors.grey[600])),
                    const SizedBox(height: 4),
                    Text('Department of $department',
                        style:
                            TextStyle(fontSize: 14, color: Colors.grey[600])),
                  ],
                ),
              ),
              const SizedBox(height: 20),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  Column(
                    children: [
                      Icon(Icons.group,
                          color: Theme.of(context).colorScheme.primary,
                          size: 30),
                      const SizedBox(height: 4),
                      Text('$groupsCount Groups',
                          style: const TextStyle(fontSize: 14)),
                    ],
                  ),
                  Column(
                    children: [
                      Icon(Icons.sentiment_satisfied,
                          color: Theme.of(context).colorScheme.primary,
                          size: 30),
                      const SizedBox(height: 4),
                      Text('$friendCount Friends',
                          style: const TextStyle(fontSize: 14)),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 25),
              // About Section with Edit Button
              Container(
                padding: const EdgeInsets.all(16.0),
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.secondaryContainer,
                  borderRadius: BorderRadius.circular(12.0),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.grey.withOpacity(0.5),
                      spreadRadius: 1,
                      blurRadius: 4,
                      offset: Offset(0, 2),
                    ),
                  ],
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('About',
                            style: TextStyle(
                                fontSize: 18, fontWeight: FontWeight.bold)),
                        SizedBox(height: 8),
                        Text(about, style: TextStyle(fontSize: 16)),
                      ],
                    ),
                    IconButton(
                      icon: Icon(Icons.edit, color: Colors.grey[600]),
                      onPressed: _editAboutDialog,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),
              // Interests Section
              Container(
                padding: const EdgeInsets.all(16.0),
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.secondaryContainer,
                  borderRadius: BorderRadius.circular(12.0),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.grey.withOpacity(0.5),
                      spreadRadius: 1,
                      blurRadius: 4,
                      offset: Offset(0, 2),
                    ),
                  ],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text('Interests',
                            style: TextStyle(
                                fontSize: 18, fontWeight: FontWeight.bold)),
                        IconButton(
                          icon: Icon(Icons.edit, color: Colors.grey[600]),
                          onPressed: _editInterests,
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8.0,
                      children: interests.map((interest) {
                        return Chip(
                          label: Text(interest,
                              style: TextStyle(
                                  color:
                                      Theme.of(context).colorScheme.onPrimary)),
                          backgroundColor:
                              Theme.of(context).colorScheme.primary,
                        );
                      }).toList(),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 20),
              // Clubs Section
              Container(
                padding: const EdgeInsets.all(16.0),
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.secondaryContainer,
                  borderRadius: BorderRadius.circular(12.0),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.grey.withOpacity(0.5),
                      spreadRadius: 1,
                      blurRadius: 4,
                      offset: Offset(0, 2),
                    ),
                  ],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Clubs',
                        style: TextStyle(
                            fontSize: 18, fontWeight: FontWeight.bold)),
                    const SizedBox(height: 8),
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Tennis Club'),
                      subtitle: const Text('Sports Department'),
                      trailing: Icon(Icons.shield_outlined,
                          color: Theme.of(context).colorScheme.primary),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),
            ],
          ),
        ),
      ),
    );
  }
}
