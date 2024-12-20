import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:uni_hub/components/club.dart';
import 'package:uni_hub/pages/clubs/club_profile_page.dart';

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
    return Scaffold(
      appBar: AppBar(
        title: Text('Manage Clubs'),
      ),
      body: FutureBuilder<List<Club>>(
        future: getClubs(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {return Center(child: CircularProgressIndicator());}
          if (snapshot.hasError) {return Center(child: Text('Error: ${snapshot.error}'));}
          if (!snapshot.hasData || snapshot.data!.isEmpty) {return Center(child: Text('No clubs available.'));}

          List<Club> clubs = snapshot.data!;

          return ListView.builder(
            itemCount: clubs.length,
            itemBuilder: (context, index) {
              Club club = clubs[index];

              return GestureDetector(
                onTap: () {
                 Navigator.push(context,
                    MaterialPageRoute(
                      builder: (context) => ClubProfilePage(club: club),
                    ),
                  );
                },
                child: ListTile(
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
                                    onPressed: () {Navigator.of(context).pop(false);},
                                    child: Text('Cancel'),
                                  ),
                                  TextButton(
                                    onPressed: () {Navigator.of(context).pop(true);},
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
                                    onPressed: () {Navigator.of(context).pop(false);},
                                    child: Text('Cancel'),
                                  ),
                                  TextButton(
                                    onPressed: () {Navigator.of(context).pop(true);},
                                    child: Text('Delete'),
                                  ),
                                ],
                              );
                            },
                          );

                          if (shouldDelete) {
                            await deleteClub(club.clubID);
                            setState(() {}); // Refresh the list after deletion
                          }
                        },
                      ),
                    ],
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }
}
