import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:fluttertoast/fluttertoast.dart';
import 'package:uni_hub/components/club.dart';
import 'package:uni_hub/pages/clubs/club_profile_page.dart';
import 'dart:io';
import 'package:fluttertoast/fluttertoast.dart';
import 'package:file_picker/file_picker.dart';
import 'package:uni_hub/services/cloudinary_service.dart';
import 'package:uni_hub/themes/pinkScaffold.dart';

class MyClubsPage extends StatefulWidget {
  const MyClubsPage({Key? key}) : super(key: key);

  @override
  State<MyClubsPage> createState() => _MyClubsPageState();
}

class _MyClubsPageState extends State<MyClubsPage> {
  final ClubsCollection clubs = ClubsCollection();
  final String? currentUserId = FirebaseAuth.instance.currentUser?.uid;

  void _showCreateClubDialog(BuildContext context) {
    final _formKey = GlobalKey<FormState>();
    final nameController = TextEditingController();
    final descriptionController = TextEditingController();
    bool isCreating = false;
    File? selectedFile;

    if (currentUserId == null) {
      Fluttertoast.showToast(
        msg: 'You must be logged in to create a club!',
        toastLength: Toast.LENGTH_SHORT,
      );
      return;
    }

    Future<void> openFilePicker() async {
      FilePickerResult? result = await FilePicker.platform.pickFiles(
        allowMultiple: false,
        allowedExtensions: ['jpg', 'jpeg', 'png', 'mp4'],
        type: FileType.custom,
      );

      if (result != null && result.files.single.path != null) {
        selectedFile = File(result.files.single.path!);
      }
    }

    showDialog(
      context: context,
      builder: (BuildContext context) {
        return StatefulBuilder(
          builder: (context, setState) {
            return AlertDialog(
              title: const Text("Create New Club"),
              content: SingleChildScrollView(
                child: Form(
                  key: _formKey,
                  child: Padding(
                    padding: const EdgeInsets.all(8.0),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        // Club Name Input
                        TextFormField(
                          controller: nameController,
                          decoration: const InputDecoration(
                            labelText: "Club Name",
                            border: OutlineInputBorder(),
                          ),
                          validator: (value) {
                            if (value == null || value.trim().isEmpty) {
                              return "Club Name is required";
                            }
                            return null;
                          },
                        ),
                        const SizedBox(height: 10),
                        // Club Description Input
                        TextFormField(
                          controller: descriptionController,
                          decoration: const InputDecoration(
                            labelText: "Club Description",
                            border: OutlineInputBorder(),
                          ),
                          maxLines: 3,
                          maxLength: 200,
                          validator: (value) {
                            if (value == null || value.trim().isEmpty) {
                              return "Club Description is required";
                            }
                            return null;
                          },
                        ),
                        const SizedBox(height: 10),
                        // File Upload
                        InkWell(
                          onTap: () async {
                            await openFilePicker();
                            setState(() {});
                          },
                          child: Container(
                            height: 150,
                            width: double.infinity,
                            decoration: BoxDecoration(
                              border: Border.all(color: Colors.grey),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: selectedFile == null
                                ? const Center(
                                    child: Text("Tap to upload file"),
                                  )
                                : Center(
                                    child: Text(
                                      "Selected: ${selectedFile!.path.split('/').last}",
                                      textAlign: TextAlign.center,
                                    ),
                                  ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: const Text("Cancel"),
                ),
                ElevatedButton(
                  onPressed: isCreating
                      ? null
                      : () async {
                          if (!_formKey.currentState!.validate()) {
                            return;
                          }

                          if (selectedFile == null) {
                            Fluttertoast.showToast(
                              msg: 'Please upload a file!',
                              toastLength: Toast.LENGTH_SHORT,
                            );
                            return;
                          }

                          final clubName = nameController.text.trim();
                          final clubDescription =
                              descriptionController.text.trim();

                          setState(() {
                            isCreating = true;
                          });

                          try {
                            // Use cloudinaryServices to upload the file
                            String? fileUrl =
                                await uploadClubImgToCloudinary(selectedFile!);

                            await clubs.createNewClub(
                              clubCreatorId: currentUserId!,
                              clubName: clubName,
                              clubDescription: clubDescription,
                              clubImageUrl: fileUrl,
                            );

                            Fluttertoast.showToast(
                              msg: 'Club "$clubName" created successfully!',
                              toastLength: Toast.LENGTH_SHORT,
                            );
                            Navigator.of(context).pop();
                          } catch (e) {
                            Fluttertoast.showToast(
                              msg: 'Error creating club. Please try again.',
                              toastLength: Toast.LENGTH_SHORT,
                            );
                          } finally {
                            setState(() {
                              isCreating = false;
                            });
                          }
                        },
                  child: isCreating
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            color: Colors.white,
                            strokeWidth: 2,
                          ),
                        )
                      : const Text("Create"),
                ),
              ],
            );
          },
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

  void _openGroupDiscussions(BuildContext context, Club club) {
    Fluttertoast.showToast(
      msg: 'Navigate to discussions for "${club.clubName}"',
      toastLength: Toast.LENGTH_SHORT,
    );
    // Implement navigation to group discussions
  }

  @override
  Widget build(BuildContext context) {
    if (currentUserId == null) {
      return const Center(
        child: Text(
          "You must be logged in to view this page.",
          style: TextStyle(fontSize: 16, color: Colors.red),
        ),
      );
    }

    return Pinkscaffold(
      appBar: AppBar(
        title: const Text('My Clubs'),
        actions: [
          IconButton(
            icon: Icon(Icons.add,
                color: Theme.of(context).colorScheme.onPrimary, size: 30),
            onPressed: () => _showCreateClubDialog(context),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16.0),
        children: [
          _buildSectionHeader("Administration"),
          _buildClubList(
            stream: clubs.getAdminClubs(currentUserId!),
            emptyMessage: "You do not administer any clubs.",
          ),
          const Divider(height: 32),
          _buildSectionHeader("Memberships"),
          _buildClubList(
            stream: clubs.getMemberClubs(currentUserId!),
            emptyMessage: "You have not joined any clubs.",
          ),
        ],
      ),
    );
  }

  Widget _buildSectionHeader(String title) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8.0),
      child: Text(
        title,
        style: TextStyle(
          fontSize: 18,
          fontWeight: FontWeight.bold,
          color: Theme.of(context).colorScheme.primary,
        ),
      ),
    );
  }

  Widget _buildClubList({
    required Stream<List<Club>> stream,
    required String emptyMessage,
  }) {
    return StreamBuilder<List<Club>>(
      stream: stream,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snapshot.hasError) {
          return const Center(
            child: Text(
              "Error fetching data. Please try again later.",
              style: TextStyle(fontSize: 16, color: Colors.red),
            ),
          );
        }
        if (!snapshot.hasData || snapshot.data!.isEmpty) {
          return Padding(
            padding: const EdgeInsets.symmetric(vertical: 8.0),
            child: Text(
              emptyMessage,
              style: const TextStyle(fontSize: 16, color: Colors.grey),
            ),
          );
        }

        final clubs = snapshot.data!;
        return Column(
          children: clubs.map((club) {
            return Card(
              elevation: 3,
              margin: const EdgeInsets.symmetric(vertical: 8),
              color: Theme.of(context).scaffoldBackgroundColor,
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        CircleAvatar(
                          backgroundColor:
                              Theme.of(context).colorScheme.primary,
                          child: const Icon(Icons.group, color: Colors.white),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                club.clubName,
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 16,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                club.clubDescription,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(color: Colors.grey),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        ElevatedButton.icon(
                          icon: Icon(
                            Icons.chat,
                            size: 16,
                            color: Theme.of(context).colorScheme.onSurface,
                          ),
                          label: Text("Discuss",
                              style:
                                  TextStyle(color: Colors.black, fontSize: 12)),
                          onPressed: () => _openGroupDiscussions(context, club),
                          style: ElevatedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 12, vertical: 8),
                            backgroundColor:
                                Theme.of(context).colorScheme.secondary,
                          ),
                        ),
                        const SizedBox(width: 8),
                        OutlinedButton.icon(
                          icon: Icon(
                            Icons.info_outline,
                            size: 16,
                            color: Theme.of(context).colorScheme.onSurface,
                          ),
                          label: Text(
                            "Profile",
                            style: TextStyle(color: Colors.black, fontSize: 12),
                          ),
                          onPressed: () =>
                              _navigateToClubProfile(context, club),
                          style: OutlinedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 12, vertical: 8),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            );
          }).toList(),
        );
      },
    );
  }
}
