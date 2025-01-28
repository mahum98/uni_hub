import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fluttertoast/fluttertoast.dart';
import 'package:uni_hub/components/club.dart';
import 'package:uni_hub/pages/clubs/club_profile_page.dart';

import '../themes/custom_scaffold.dart';

class ManageClubsPage extends StatefulWidget {
  @override
  State<ManageClubsPage> createState() {
    return ManageClubsPageState();
  }
}

class ManageClubsPageState extends State<ManageClubsPage> {
  Future<List<Club>> getClubs() async {
    try {
      QuerySnapshot snapshot =
          await FirebaseFirestore.instance.collection('clubs').get();
      List<Club> clubs = snapshot.docs.map((doc) {
        return Club.fromFirestore(doc.data() as Map<String, dynamic>, doc.id);
      }).toList();

      return clubs;
    } catch (e) {
      print('Error fetching clubs: $e');
      return [];
    }
  }

  // Delete a club
  Future<void> deleteClub(String clubID) async {
    try {
      await FirebaseFirestore.instance.collection('clubs').doc(clubID).delete();
      print('Club $clubID deleted successfully');
    } catch (e) {
      print('Error deleting club: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
      child: CustomScaffold(
        appBar: AppBar(
          title: const Text('Club Management'),
          bottom: const TabBar(
            dividerHeight: 1,
            indicatorSize: TabBarIndicatorSize.label,
            indicatorColor: Colors.deepPurple,
            automaticIndicatorColorAdjustment: true,
            indicator: BoxDecoration(
                borderRadius: BorderRadius.only(
                    topRight: Radius.circular(5), topLeft: Radius.circular(5))),
            tabs: [
              Tab(text: 'Clubs'),
              Tab(text: 'Creation Requests'),
            ],
          ),
        ),
        body: TabBarView(
          children: [
            _buildClubs(),
            _buildCreationRequests(),
          ],
        ),
      ),
    );
  }

  Widget _buildClubs() {
    return Column(
      children: [
        FutureBuilder<List<Club>>(
          future: getClubs(),
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return Center(child: CircularProgressIndicator());
            }
            if (snapshot.hasError) {
              return Center(child: Text('Error: ${snapshot.error}'));
            }
            if (!snapshot.hasData || snapshot.data!.isEmpty) {
              return Center(child: Text('No clubs available.'));
            }

            List<Club> clubs = snapshot.data!;

            return Expanded(
              child: ListView.builder(
                itemCount: clubs.length,
                itemBuilder: (context, index) {
                  Club club = clubs[index];

                  return GestureDetector(
                    onTap: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (context) => ClubProfilePage(club: club),
                        ),
                      );
                    },
                    child: club.status != 'active'
                        ? SizedBox.shrink()
                        : ListTile(
                            title: Text(club.clubName),
                            subtitle: Text(club.clubDescription),
                            trailing: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                IconButton(
                                  icon: Icon(Icons.report_problem),
                                  onPressed: () async {
                                    // Trigger the report action (can be used to report an issue with the club)
                                    bool shouldReport = await showDialog(
                                      context: context,
                                      builder: (BuildContext context) {
                                        return AlertDialog(
                                          title: Text('Issue Warning'),
                                          content: Text('Issue warning?'),
                                          actions: [
                                            TextButton(
                                              onPressed: () {
                                                Navigator.of(context)
                                                    .pop(false);
                                              },
                                              child: Text('Cancel'),
                                            ),
                                            TextButton(
                                              onPressed: () {
                                                Navigator.of(context).pop(true);
                                              },
                                              child: Text('Report'),
                                            ),
                                          ],
                                        );
                                      },
                                    );
                                    if (shouldReport) {
                                      // Handle the report action here (e.g., notify admin)
                                      print('Club ${club.clubID} reported');
                                    }
                                  },
                                ),
                                IconButton(
                                  icon: Icon(Icons.delete),
                                  onPressed: () async {
                                    // Confirm before deleting
                                    bool shouldDelete = await showDialog(
                                      context: context,
                                      builder: (BuildContext context) {
                                        return AlertDialog(
                                          title: Text('Confirm Delete'),
                                          content: Text(
                                              'Are you sure you want to delete this club?'),
                                          actions: [
                                            TextButton(
                                              onPressed: () {
                                                Navigator.of(context)
                                                    .pop(false);
                                              },
                                              child: Text('Cancel'),
                                            ),
                                            TextButton(
                                              onPressed: () {
                                                Navigator.of(context).pop(true);
                                              },
                                              child: Text('Delete'),
                                            ),
                                          ],
                                        );
                                      },
                                    );

                                    if (shouldDelete) {
                                      await deleteClub(club.clubID);
                                      setState(
                                          () {}); // Refresh the list after deletion
                                    }
                                  },
                                ),
                              ],
                            ),
                          ),
                  );
                },
              ),
            );
          },
        )
      ],
    );
  }

  Future<void> approveRequest(String requestID) async {
    try {
      final clubsCollection = ClubsCollection();
      await clubsCollection.approveClubCreationRequest(requestID);
      Fluttertoast.showToast(msg: "Request approved successfully.");
    } catch (e) {
      Fluttertoast.showToast(msg: "Error approving request: $e");
    }
  }

  Stream<List<Map<String, dynamic>>> getPendingClubCreationRequests() {
    return FirebaseFirestore.instance
        .collection('clubCreationRequests')
        .where('status', isEqualTo: 'pending')
        .snapshots()
        .map((snapshot) {
      return snapshot.docs.map((doc) {
        Map<String, dynamic> data = doc.data();
        data['id'] = doc.id; // Add document ID for reference
        return data;
      }).toList();
    });
  }

  Future<void> rejectRequest(String requestID) async {
    try {
      final clubsCollection = ClubsCollection();
      await clubsCollection.rejectClubCreationRequest(requestID);
      Fluttertoast.showToast(msg: "Request rejected successfully.");
    } catch (e) {
      Fluttertoast.showToast(msg: "Error rejecting request: $e");
    }
  }

  Widget _buildCreationRequests() {
    return Column(
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              "Club Creation Requests",
              style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
            ),
            IconButton(
                onPressed: () => setState(() {}), icon: Icon(Icons.refresh))
          ],
        ),
        Expanded(
          child: StreamBuilder(
            stream: getPendingClubCreationRequests(),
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
                      for (var club in requests) {
                        ClubsCollection()
                            .approveClubCreationRequest(club['clubId']);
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
                      for (var club in requests) {
                        ClubsCollection()
                            .rejectClubCreationRequest(club['clubId']);
                      }
                      setState(() {});
                      Fluttertoast.showToast(
                          msg: 'all requests denied successfully');
                    },
                  ),
                  const SizedBox(height: 8),
                  const SizedBox(height: 8),
                  Expanded(
                    child: ListView.builder(
                      itemCount: requests.length,
                      itemBuilder: (context, index) {
                        final request = requests[index];
                        return Card(
                          margin:
                              EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                          child: ListTile(
                            title: Text(request['clubName']),
                            subtitle:
                                Text("Purpose: ${request['clubDescription']}"),
                            trailing: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                IconButton(
                                  icon: Icon(Icons.check, color: Colors.green),
                                  onPressed: () =>
                                      approveRequest(request['id']),
                                ),
                                IconButton(
                                  icon: Icon(Icons.close, color: Colors.red),
                                  onPressed: () => rejectRequest(request['id']),
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                  )
                ],
              );
            },
          ),
        ),
      ],
    );
  }
}
