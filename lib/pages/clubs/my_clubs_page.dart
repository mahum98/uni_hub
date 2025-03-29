import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:fluttertoast/fluttertoast.dart';
import 'package:uni_hub/components/club.dart';
import 'package:uni_hub/pages/clubs/club_profile_page.dart';
import 'package:uni_hub/services/cloudinary_service.dart';
import 'package:uni_hub/themes/pinkScaffold.dart';

import '../chats/club_chat_screen.dart';

class MyClubsPage extends StatefulWidget {
  const MyClubsPage({Key? key}) : super(key: key);

  @override
  State<MyClubsPage> createState() => _MyClubsPageState();
}

class _MyClubsPageState extends State<MyClubsPage> {
  final ClubsCollection clubs = ClubsCollection();
  final String? currentUserId = FirebaseAuth.instance.currentUser?.uid;

  // create club
  void _showCreateClubDialog(BuildContext context) {
    final _formKey = GlobalKey<FormState>();
    final nameController = TextEditingController();
    final purposeController = TextEditingController();
    final descriptionController = TextEditingController();
    bool isCreating = false;
    File? selectedFile;
    bool isPublic = false;
    bool _isNameValid = true;
    String? _errorMessage;

    Future<void> _validateClubName(String value) async {
      if (value.trim().isEmpty) {
        setState(() {
          _isNameValid = false;
          _errorMessage = "Club Name is required";
        });
        return;
      }
      final doc = await ClubsCollection()
          .clubsCollection
          .where('clubName', isEqualTo: value.trim())
          .get();

      setState(() {
        if (doc.docs.isNotEmpty) {
          _isNameValid = false;
          _errorMessage = "Club name already exists";
        } else {
          _isNameValid = true;
          _errorMessage = null;
        }
      });
    }

    if (currentUserId == null) {
      Fluttertoast.showToast(
        msg: 'You must be logged in to create a club!',
        toastLength: Toast.LENGTH_SHORT,
      );
      return;
    }
// choose cover image/logo for club
    Future<void> openFilePicker() async {
      FilePickerResult? result = await FilePicker.platform.pickFiles(
        allowMultiple: false,
        allowedExtensions: ['jpg', 'jpeg', 'png'], // Restrict to image types
        type: FileType.custom,
      );
      if (result != null && result.files.single.path != null) {
        final file = File(result.files.single.path!);
        final fileSizeInBytes = await file.length(); // Get file size in bytes
        const maxSizeInBytes = 5 * 1024 * 1024; // 5MB limit

        // Check file size
        if (fileSizeInBytes > maxSizeInBytes) {
          Fluttertoast.showToast(
            msg: 'File size exceeds 5MB limit. Please choose a smaller image.',
            toastLength: Toast.LENGTH_LONG,
          );
          return;
        }

        // Check file extension (already restricted by allowedExtensions but adding for clarity)
        final extension = result.files.single.extension?.toLowerCase();
        if (extension == null || !['jpg', 'jpeg', 'png'].contains(extension)) {
          Fluttertoast.showToast(
            msg: 'Only JPG, JPEG, and PNG images are allowed.',
            toastLength: Toast.LENGTH_LONG,
          );
          return;
        }

        // If all checks pass update selected file
        selectedFile = file;
      }
    }

    showDialog(
      context: context,
      barrierDismissible: !isCreating,
      builder: (BuildContext context) {
        return StatefulBuilder(
          builder: (context, setState) {
            final screenWidth = MediaQuery.of(context).size.width;
            return AbsorbPointer(
              absorbing: isCreating,
              child: AlertDialog(
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(20),
                ),
                titlePadding: const EdgeInsets.all(16),
                title: Center(
                  child: Text(
                    "Create New Club",
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 24,
                      color: Theme.of(context).primaryColor,
                    ),
                  ),
                ),
                content: SizedBox(
                  width: screenWidth * 0.9,
                  child: SingleChildScrollView(
                    child: Form(
                      key: _formKey,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // Club Name Input
                          TextFormField(
                            controller: nameController,
                            decoration: InputDecoration(
                              labelText: "Club Name",
                              labelStyle: TextStyle(
                                color: Theme.of(context).primaryColor,
                                fontSize: 16,
                              ),
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                            onChanged: (value) async =>
                                await _validateClubName(value),
                            validator: (value) {
                              if (value == null || value.trim().isEmpty) {
                                return "Club Name is required";
                              }
                              return null;
                            },
                          ),
                          const SizedBox(height: 20),
                          //club purpose
                          TextFormField(
                            controller: purposeController,
                            decoration: InputDecoration(
                              labelText: "Purpose",
                              hintText:
                                  "Describe purpose of creating a new club",
                              labelStyle: TextStyle(
                                color: Theme.of(context).primaryColor,
                                fontSize: 16,
                              ),
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                            maxLines: 2,
                            maxLength: 100,
                            validator: (value) {
                              if (value == null || value.trim().isEmpty) {
                                return "Club Purpose is required";
                              }
                              return null;
                            },
                          ),
                          const SizedBox(height: 20),
                          // Club Description Input
                          TextFormField(
                            controller: descriptionController,
                            decoration: InputDecoration(
                              labelText: "Club Description",
                              labelStyle: TextStyle(
                                color: Theme.of(context).primaryColor,
                                fontSize: 16,
                              ),
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                            maxLines: 4,
                            maxLength: 200,
                            validator: (value) {
                              if (value == null || value.trim().isEmpty) {
                                return "Club Description is required";
                              }
                              return null;
                            },
                          ),
                          const SizedBox(height: 20),
                          //make club public?
                          SwitchListTile(
                            title: Text('make club public'),
                            subtitle: isPublic
                                ? Text('anyone can join')
                                : Text(
                                    'students can only join on admin\'s approval'),
                            value: isPublic,
                            onChanged: (value) =>
                                setState(() => isPublic = value),
                          ),
                          // File Upload Section
                          GestureDetector(
                            onTap: () async {
                              await openFilePicker();
                              setState(() {});
                            },
                            child: Container(
                              height: 180,
                              width: double.infinity,
                              decoration: BoxDecoration(
                                color: selectedFile == null
                                    ? Colors.grey[200]
                                    : Colors.green[50],
                                border: Border.all(
                                  color: selectedFile == null
                                      ? Colors.grey
                                      : Theme.of(context).primaryColor,
                                  width: 2,
                                ),
                                borderRadius: BorderRadius.circular(16),
                              ),
                              child: Center(
                                child: selectedFile == null
                                    ? Column(
                                        mainAxisAlignment:
                                            MainAxisAlignment.center,
                                        children: [
                                          Icon(Icons.upload_file,
                                              size: 40,
                                              color: Colors.grey[700]),
                                          const SizedBox(height: 8),
                                          Text(
                                            "Tap to upload image",
                                            style: TextStyle(
                                              color: Colors.grey[600],
                                              fontSize: 16,
                                            ),
                                          ),
                                        ],
                                      )
                                    : Column(
                                        mainAxisAlignment:
                                            MainAxisAlignment.center,
                                        children: [
                                          Icon(Icons.check_circle,
                                              size: 40,
                                              color: Colors.green[700]),
                                          const SizedBox(height: 8),
                                          Text(
                                            "Selected: ${selectedFile!.path.split('/').last}",
                                            textAlign: TextAlign.center,
                                            style: TextStyle(
                                              color: Colors.green[700],
                                              fontSize: 14,
                                            ),
                                          ),
                                        ],
                                      ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                actionsPadding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                actionsAlignment: MainAxisAlignment.spaceBetween,
                actions: [
                  TextButton(
                    onPressed: () =>
                        isCreating ? null : Navigator.of(context).pop(),
                    style: TextButton.styleFrom(
                      textStyle: TextStyle(fontSize: 16),
                    ),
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

                            if (!_isNameValid) {
                              Fluttertoast.showToast(
                                msg: 'Club name already exists!',
                                toastLength: Toast.LENGTH_SHORT,
                              );
                              return;
                            }
                            final clubName = nameController.text.trim();
                            final purpose = purposeController.text.trim();
                            final clubDescription =
                                descriptionController.text.trim();

                            setState(() {
                              isCreating = true;
                            });

                            try {
                              // Use cloudinaryServices to upload the file
                              String? fileUrl = await uploadClubImgToCloudinary(
                                  selectedFile!);

                              await clubs.createNewClubRequest(
                                clubCreatorId: currentUserId!,
                                clubName: clubName,
                                purpose: purpose,
                                clubDescription: clubDescription,
                                clubImageUrl: fileUrl,
                                isPublic: isPublic,
                              );

                              Fluttertoast.showToast(
                                msg:
                                    'Club "$clubName" creation request sent for approval!',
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
                    style: ElevatedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 24, vertical: 12),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    child: isCreating
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              color: Colors.white,
                              strokeWidth: 2,
                            ),
                          )
                        : const Text(
                            "Create",
                            style: TextStyle(fontSize: 16),
                          ),
                  ),
                ],
              ),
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

  void _openGroupDiscussions(BuildContext context, Club club) async {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => ClubChatScreen(
          chatId: club.clubID,
          clubName: club.clubName,
        ),
      ),
    );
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
          FutureBuilder(
            future: clubs.getRequestedClubs(currentUserId!),
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) {
                return const SizedBox.shrink();
              }
              if (snapshot.hasError) {
                return Center(
                  child: Text(
                    "Error fetching data. Please try again later ${snapshot.error.toString()}",
                    style: TextStyle(fontSize: 16, color: Colors.red),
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
                                child: const Icon(Icons.group,
                                    color: Colors.white),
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
                                      'membership pending approval...',
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style:
                                          const TextStyle(color: Colors.grey),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                        ],
                      ),
                    ),
                  );
                }).toList(),
              );
            },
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
                                club.status == 'pending'
                                    ? 'club creation pending approval...'
                                    : club.status == 'suspended'
                                        ? 'club suspended'
                                        : club.clubDescription,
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
                    club.status != 'suspended' || club.status != 'pending'
                        ? Row(
                            mainAxisAlignment: MainAxisAlignment.end,
                            children: [
                              ElevatedButton.icon(
                                icon: Icon(
                                  Icons.chat,
                                  size: 16,
                                  color:
                                      Theme.of(context).colorScheme.onSurface,
                                ),
                                label: Text("Discuss",
                                    style: TextStyle(
                                        color: Colors.black, fontSize: 12)),
                                onPressed: () => club.status != 'suspended'
                                    ? _openGroupDiscussions(context, club)
                                    : null,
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
                                  color:
                                      Theme.of(context).colorScheme.onSurface,
                                ),
                                label: Text(
                                  "Profile",
                                  style: TextStyle(
                                      color: Colors.black, fontSize: 12),
                                ),
                                onPressed: () => club.status != 'suspended'
                                    ? _navigateToClubProfile(context, club)
                                    : null,
                                style: OutlinedButton.styleFrom(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 12, vertical: 8),
                                ),
                              ),
                            ],
                          )
                        : SizedBox.shrink(),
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
