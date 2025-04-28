import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:fluttertoast/fluttertoast.dart';
import 'package:intl/src/intl/date_format.dart';
import 'package:uni_hub/pages/home/searched_profile.dart';
import 'package:uni_hub/services/fcm.dart';

import '../../components/club.dart';
import '../../components/join_request.dart';
import '../../components/user.dart';
import '../../themes/custom_scaffold.dart';

class ClubManagementPage extends StatefulWidget {
  final String clubId;

  const ClubManagementPage({Key? key, required this.clubId}) : super(key: key);

  @override
  State<ClubManagementPage> createState() {
    return ClubManagementPageState();
  }
}

class ClubManagementPageState extends State<ClubManagementPage> {
  @override
  void initState() {
    super.initState();
  }

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
      child: CustomScaffold(
        appBar: AppBar(
          title: const Text('Club Management'),
          bottom: TabBar(
            splashBorderRadius: BorderRadius.circular(10),
            indicatorSize: TabBarIndicatorSize.tab,
            labelColor: Colors.white60,
            unselectedLabelColor: Colors.black38,
            indicator: BoxDecoration(
                color: Theme.of(context).primaryColor,
                borderRadius: BorderRadius.only(
                    topLeft: Radius.circular(10),
                    topRight: Radius.circular(10))),
            tabs: [
              Tab(text: 'Announcements'),
              Tab(text: 'Join Requests'),
            ],
          ),
        ),
        body: TabBarView(
          children: [
            _buildAnnouncements(),
            _buildJoinRequests(),
          ],
        ),
        floatingActionButton: FloatingActionButton(
          onPressed: () => _createAnnouncementDialog(context, widget.clubId)
              .then((value) => {if (value == true) setState(() {})}),
          child: const Icon(Icons.add),
        ),
      ),
    );
  }

  Widget _buildAnnouncements() {
    return SingleChildScrollView(
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                "Club Announcements",
                style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
              ),
              IconButton(
                  onPressed: () => setState(() {}), icon: Icon(Icons.refresh))
            ],
          ),
          const SizedBox(height: 16),
          FutureBuilder<List<Map<String, dynamic>>>(
            future: _loadAnnouncements(),
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) {
                return const Center(child: CircularProgressIndicator());
              } else if (snapshot.hasError) {
                print(snapshot.error);
                return const Text("Failed to load announcements.");
              } else if (!snapshot.hasData || snapshot.data!.isEmpty) {
                return const Text("No announcements available.");
              }
              final announcements = snapshot.data!;

              return ListView.builder(
                shrinkWrap: true,
                physics: NeverScrollableScrollPhysics(),
                // Prevents nested scrolling issues
                itemCount: announcements.length,
                itemBuilder: (context, index) {
                  final rawTimestamp = announcements[index]['timestamp'];
                  final DateTime dateTime = rawTimestamp.toDate();
                  final String formattedTime =
                      DateFormat('MMM d, h:mm a').format(dateTime);
                  return Card(
                    margin: const EdgeInsets.symmetric(vertical: 8),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                    elevation: 2,
                    child: ListTile(
                      contentPadding: const EdgeInsets.all(16),
                      title: Text(
                        announcements[index]['title'],
                        style: Theme.of(context).textTheme.bodyLarge,
                      ),
                      subtitle: Text(announcements[index]['content']),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            formattedTime,
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                          IconButton(
                            icon: const Icon(Icons.edit, color: Colors.blue),
                            onPressed: () => _createAnnouncementDialog(
                              context,
                              widget.clubId,
                              announcements[index],
                            ),
                          ),
                          IconButton(
                            icon: const Icon(Icons.delete, color: Colors.red),
                            onPressed: () => _deleteAnnouncement(
                                widget.clubId, announcements[index]['title']),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              );
            },
          ),
          // for space at the end so last tile doesnt get covered by the floating action btn:
          SizedBox(height: 20),
        ],
      ),
    );
  }

  Future<List<Map<String, dynamic>>>? _loadAnnouncements() {
    return ClubsCollection().getAnnouncements(widget.clubId);
  }

  Future _createAnnouncementDialog(BuildContext context, String clubID,
      [Map<String, dynamic>? announcement]) {
// If `announcement` is null, use default values
    final TextEditingController _titleController = TextEditingController(
      text: announcement?['title'] ?? '', // Pre-fill if data is provided
    );
    final TextEditingController _contentController = TextEditingController(
      text: announcement?['content'] ?? '', // Pre-fill if data is provided
    );
    String _selectedDuration =
        announcement?['duration']?.toString() ?? "1"; // Default to "1 day"

    return showDialog(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          title: Text(announcement == null
              ? "Create Announcement"
              : "Edit Announcement"),
          content: StatefulBuilder(
            builder: (BuildContext context, StateSetter setState) {
              return SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    announcement == null
                        ? TextField(
                            controller: _titleController,
                            maxLength: 20,
                            maxLines: 1,
                            decoration: const InputDecoration(
                              labelText: "Title",
                              border: OutlineInputBorder(),
                            ),
                          )
                        : SizedBox.shrink(),
                    const SizedBox(height: 10),
                    TextField(
                      controller: _contentController,
                      maxLength: 100,
                      decoration: const InputDecoration(
                        labelText: "Content",
                        border: OutlineInputBorder(),
                      ),
                      maxLines: 2,
                    ),
                    const SizedBox(height: 20),
                    const Text(
                      "Choose Duration:",
                      style: TextStyle(fontWeight: FontWeight.bold),
                    ),
                    Column(
                      children: [
                        RadioListTile<String>(
                          title: const Text("1 day"),
                          value: "1",
                          groupValue: _selectedDuration,
                          onChanged: (value) {
                            setState(() {
                              _selectedDuration = value!;
                            });
                          },
                        ),
                        RadioListTile<String>(
                          title: const Text("7 Days"),
                          value: "7",
                          groupValue: _selectedDuration,
                          onChanged: (value) {
                            setState(() {
                              _selectedDuration = value!;
                            });
                          },
                        ),
                        RadioListTile<String>(
                          title: const Text("30 Days"),
                          value: "30",
                          groupValue: _selectedDuration,
                          onChanged: (value) {
                            setState(() {
                              _selectedDuration = value!;
                            });
                          },
                        ),
                      ],
                    ),
                  ],
                ),
              );
            },
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.pop(context); // Close the dialog
              },
              child: const Text("Cancel"),
            ),
            ElevatedButton(
              onPressed: () async {
                final String title = _titleController.text.trim();
                final String content = _contentController.text.trim();
                final Timestamp timestamp = Timestamp.now();
                final int duration = int.parse(_selectedDuration);

                if (title.isEmpty || content.isEmpty) {
                  Fluttertoast.showToast(msg: "Please fill in all fields");
                  return;
                }

                try {
                  final annRef = ClubsCollection()
                      .clubsCollection
                      .doc(clubID)
                      .collection('announcements')
                      .doc(announcement?['title'] ?? title);

                  // If editing, update existing, otherwise create new
                  await annRef.set({
                    'content': content,
                    'timestamp': timestamp,
                    'duration': duration,
                  }, SetOptions(merge: true)); // Merge data if existing
                  Navigator.pop(context, true);
                  Fluttertoast.showToast(
                    msg: announcement == null
                        ? "Announcement created successfully"
                        : "Announcement updated successfully",
                  );
                  final clubName = await ClubsCollection().getClubName(clubID);
                  await FCMService().sendNotificationToTopic(
                      clubID, title, clubName, {
                    'type': 'club_announcement',
                    'clubId': clubID,
                    'content': content
                  });
                } catch (error) {
                  Fluttertoast.showToast(msg: "Error: $error");
                }
              },
              child: Text(announcement == null ? "Create" : "Save"),
            ),
          ],
        );
      },
    );
  }

  /*void _createAnnouncementDialog(
      BuildContext context, String clubID, Map<String, dynamic>? announcement) {
    final TextEditingController _titleController = TextEditingController();
    final TextEditingController _contentController = TextEditingController();
    String _selectedDuration = "1 day"; // Default selected duration

    showDialog(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          title: const Text("Create Announcement"),
          content: StatefulBuilder(
            builder: (BuildContext context, StateSetter setState) {
              return SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    TextField(
                      controller: _titleController,
                      maxLength: 20,
                      decoration: const InputDecoration(
                        labelText: "Title",
                        border: OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: _contentController,
                      maxLength: 80,
                      decoration: const InputDecoration(
                        labelText: "Content",
                        border: OutlineInputBorder(),
                      ),
                      maxLines: 5,
                    ),
                    const SizedBox(height: 20),
                    const Text(
                      "Choose Duration:",
                      style: TextStyle(fontWeight: FontWeight.bold),
                    ),
                    Column(
                      children: [
                        RadioListTile<String>(
                          title: const Text("1 day"),
                          value: "1",
                          groupValue: _selectedDuration,
                          onChanged: (value) {
                            setState(() {
                              _selectedDuration = value!;
                            });
                          },
                        ),
                        RadioListTile<String>(
                          title: const Text("7 Days"),
                          value: "7",
                          groupValue: _selectedDuration,
                          onChanged: (value) {
                            setState(() {
                              _selectedDuration = value!;
                            });
                          },
                        ),
                        RadioListTile<String>(
                          title: const Text("30 Days"),
                          value: "30",
                          groupValue: _selectedDuration,
                          onChanged: (value) {
                            setState(() {
                              _selectedDuration = value!;
                            });
                          },
                        ),
                      ],
                    ),
                  ],
                ),
              );
            },
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.pop(context); // Close the dialog
              },
              child: const Text("Cancel"),
            ),
            ElevatedButton(
              onPressed: () async {
                final String title = _titleController.text.trim();
                final String content = _contentController.text.trim();
                final Timestamp timestamp = Timestamp.now();
                final int duration = int.parse(_selectedDuration);
                if (title.isEmpty || content.isEmpty) {
                  Fluttertoast.showToast(msg:"Please fill in all fields")),
                  );
                  return;
                }

                try {
                  final announcementRef = ClubsCollection()
                      .clubsCollection
                      .doc(clubID)
                      .collection('announcements')
                      .doc(title);
                  await announcementRef.set({
                    'content': content,
                    'timestamp': timestamp,
                    'duration': duration,
                  });

                  print(
                      "Announcement Created: Title: $title, Content: $content");

                  // Clear the text fields
                  _titleController.clear();
                  _contentController.clear();

                  // Close the dialog
                  Navigator.pop(context);

                  // Show a success message
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                        content: Text("Announcement created successfully")),
                  );
                } catch (error) {
                  Fluttertoast.showToast(msg:"Error: $error")),
                  );
                }
              },
              child: const Text("Create"),
            ),
          ],
        );
      },
    );
  }*/

/*
  void _editAnnouncementDialog(
      BuildContext context, String clubID, Map<String, dynamic> announcement) {
    final TextEditingController _titleController =
        TextEditingController(text: announcement['title']);
    final TextEditingController _contentController =
        TextEditingController(text: announcement['content']);

    showDialog(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          title: const Text("Edit Announcement"),
          content: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TextField(
                  controller: _titleController,
                  decoration: const InputDecoration(
                    labelText: "Title",
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _contentController,
                  decoration: const InputDecoration(
                    labelText: "Content",
                    border: OutlineInputBorder(),
                  ),
                  maxLines: 5,
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.pop(context);
              },
              child: const Text("Cancel"),
            ),
            ElevatedButton(
              onPressed: () async {
                final String updatedTitle = _titleController.text.trim();
                final String updatedContent = _contentController.text.trim();
                if (updatedTitle.isEmpty || updatedContent.isEmpty) {
                  Fluttertoast.showToast(msg:"Please fill in all fields")),
                  );
                  return;
                }

                try {
                  final annRef = ClubsCollection()
                      .clubsCollection
                      .doc(clubID)
                      .collection('announcements')
                      .doc(announcement['title']);
                  await annRef.update({
                    'title': updatedTitle,
                    'content': updatedContent,
                  });

                  print("Announcement Updated: $updatedTitle");

                  Navigator.pop(context);

                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                        content: Text("Announcement updated successfully")),
                  );
                } catch (error) {
                  Fluttertoast.showToast(msg:"Error: $error")),
                  );
                }
              },
              child: const Text("Save"),
            ),
          ],
        );
      },
    );
  }
*/

  Future<void> _deleteAnnouncement(String clubID, String title) async {
    try {
      final annRef = ClubsCollection()
          .clubsCollection
          .doc(clubID)
          .collection('announcements')
          .doc(title);
      await annRef.delete();
      Fluttertoast.showToast(msg: "Announcement deleted successfully");
      setState(() {}); // bit crude
    } catch (error) {
      Fluttertoast.showToast(msg: "Error: $error");
    }
  }

/*
  Widget _buildAnnouncements() {
    return Padding(
      padding: const EdgeInsets.all(8.0),
      child:  FutureBuilder<List<Map<String, dynamic>>>(
          future: _loadAnnouncements(),
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const CircularProgressIndicator();
            } else if (snapshot.hasError) {
              print(snapshot.error);
              return const Text("Failed to load announcements.");
            } else if (!snapshot.hasData || snapshot.data!.isEmpty) {
              return const Text("No announcements available.");
            }
            final announcements = snapshot.data!;

            return Expanded(
              child: ListView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: announcements.length,
                itemBuilder: (context, index) {
                  final rawTimestamp =
                  announcements[index]['timestamp']; // Firebase Timestamp
                  final DateTime dateTime =
                  rawTimestamp.toDate(); // Convert to DateTime
                  final String formattedTime =
                  DateFormat('MMM d, h:mm a').format(dateTime);
                  return Card(
            margin: const EdgeInsets.symmetric(vertical: 8),
            elevation: 2,
            child: ListTile(
              title: Text(announcements[index]),
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton(
                    icon: const Icon(Icons.edit, color: Colors.blue),
                    onPressed: () => _editAnnouncement(index),
                  ),
                  IconButton(
                    icon: const Icon(Icons.delete, color: Colors.red),
                    onPressed: () => _deleteAnnouncement(index),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
*/
  Widget _buildJoinRequests() {
    return SingleChildScrollView(
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                "Club Join Requests",
                style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
              ),
              IconButton(
                  onPressed: () => setState(() {}), icon: Icon(Icons.refresh))
            ],
          ),
          Padding(
            padding: const EdgeInsets.all(8.0),
            child: FutureBuilder<List<StudentUser>>(
              future: JoinRequest().getPendingRequests(widget.clubId),
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                } else if (snapshot.hasError) {
                  return const Center(
                      child: Text("Failed to load join requests."));
                } else if (!snapshot.hasData || snapshot.data!.isEmpty) {
                  return const Center(child: Text("No pending join requests."));
                }

                final requests = snapshot.data!;
                return Column(
                  children: [
                    ElevatedButton.icon(
                      icon: const Icon(Icons.check),
                      label: const Text("Approve All"),
                      onPressed: () {
                        for (var user in requests) {
                          JoinRequest()
                              .approveRequest(widget.clubId, user.userID);
                        }
                        setState(() {});
                        Fluttertoast.showToast(
                            msg: 'all requests approved successfully');
                      },
                    ),
                    ElevatedButton.icon(
                      icon: const Icon(Icons.close),
                      label: const Text("Deny All"),
                      onPressed: () {
                        for (var user in requests) {
                          JoinRequest().denyRequest(widget.clubId, user.userID);
                        }
                        setState(() {});
                        Fluttertoast.showToast(
                            msg: 'all requests denied successfully');
                      },
                    ),
                    const SizedBox(height: 8),
                    ListView.builder(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      itemCount: requests.length,
                      itemBuilder: (context, index) {
                        final user = requests[index];
                        return Card(
                          margin: const EdgeInsets.symmetric(vertical: 8),
                          elevation: 2,
                          child: ListTile(
                            title: Text(user.username),
                            subtitle: Text(user.email),
                            leading: CircleAvatar(
                              child: Text(user.username[0].toUpperCase()),
                            ),
                            trailing: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                IconButton(
                                  icon: const Icon(Icons.check,
                                      color: Colors.green),
                                  onPressed: () {
                                    JoinRequest()
                                        .approveRequest(
                                            widget.clubId, user.userID)
                                        .then((value) {
                                      if (value == true) {
                                        Fluttertoast.showToast(
                                            msg: 'request approved!');
                                        setState(() {});
                                      }
                                      Fluttertoast.showToast(
                                          msg:
                                              'error: failed to approve request');
                                    });
                                  },
                                ),
                                IconButton(
                                  icon: const Icon(Icons.close,
                                      color: Colors.red),
                                  onPressed: () {
                                    JoinRequest()
                                        .denyRequest(widget.clubId, user.userID)
                                        .then((value) {
                                      if (value == true) {
                                        Fluttertoast.showToast(
                                            msg: 'request denied');
                                        setState(() {});
                                      }
                                      Fluttertoast.showToast(
                                          msg: 'error: failed to deny request');
                                    });
                                  },
                                ),
                              ],
                            ),
                            onTap: () => _viewProfile(context, user),
                          ),
                        );
                      },
                    ),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }

/*
  void _addAnnouncement() {
    showDialog(
      context: context,
      builder: (context) {
        TextEditingController controller = TextEditingController();
        return AlertDialog(
          title: const Text("Add Announcement"),
          content: TextField(
            controller: controller,
            decoration: const InputDecoration(hintText: "Enter announcement"),
          ),
          actions: [
            TextButton(
              onPressed: () {
                setState(() {
                  announcements.add(controller.text);
                });
                Navigator.of(context).pop();
              },
              child: const Text("Add"),
            ),
          ],
        );
      },
    );
  }
*/

  /* void _editAnnouncement(String title) {
    showDialog(
      context: context,
      builder: (context) {
        TextEditingController controller =
            TextEditingController(text: title);
        return AlertDialog(
          title: const Text("Edit Announcement"),
          content: TextField(
            controller: controller,
            decoration: const InputDecoration(hintText: "Edit announcement"),
          ),
          actions: [
            TextButton(
              onPressed: () {
                setState(() {
                  announcements[index] = controller.text;
                });
                Navigator.of(context).pop();
              },
              child: const Text("Save"),
            ),
          ],
        );
      },
    );
  }

  void _deleteAnnouncement(int index) {
    setState(() {
      announcements.removeAt(index);
    });
  }
*/
  void _viewProfile(BuildContext context, StudentUser user) {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => SearchedProfile(user: user)),
    );
  }
}
