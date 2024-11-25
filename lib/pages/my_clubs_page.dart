import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:fluttertoast/fluttertoast.dart';
import 'package:uni_hub/components/club.dart';
import 'package:uni_hub/components/user.dart';
import 'package:uni_hub/themes/custom_scaffold.dart';

// class MyClubsPage extends StatefulWidget {
//   const MyClubsPage({Key? key}) : super(key: key);
//
//   @override
//   State<MyClubsPage> createState() => _MyClubsPageState();
// }
//
// class _MyClubsPageState extends State<MyClubsPage> {
//   final CollectionReference clubsCollection = FirebaseFirestore.instance.collection('clubs');
//   final UsersCollection usersCollection = UsersCollection(); // Create instance
//   late String currentUserId;
//   late String currentUserName;// Store the current user's ID
//   late Stream<List<Club>> adminClubsStream; // Stream for admin clubs
//   late Stream<List<Club>> memberClubsStream; // Stream for clubs where the user is a member but not admin
//
//   @override
//   void initState() {
//     super.initState();
//     // Initialize the currentUserId
//     currentUserId = FirebaseAuth.instance.currentUser!.uid;
//     cuurentUserName = UsersCollection().getCurrentUserDetails(username);
//     // Fetch admin clubs for the current user
//     _initializeAdminClubsStream();
//     // Fetch member clubs where user is a member (not admin)
//     _initializeMemberClubsStream();
//   }
//
//   Future<void> _initializeAdminClubsStream() async {
//     try {
//       // Get the admin clubs stream
//       final stream = ClubsCollection().getAdminClubs(currentUserId);
//       setState(() {
//         adminClubsStream = stream; // Set the stream after fetching the data
//       });
//     } catch (e) {
//       print("Error fetching admin clubs: $e");
//       setState(() {
//         adminClubsStream =
//             Stream.value([]); // Fallback to empty stream in case of error
//       });
//     }
//   }
//
//   Future<void> _initializeMemberClubsStream() async {
//     try {
//       // Get all clubs the user is a member of, excluding the admin ones
//       final stream = ClubsCollection().getMemberClubs(currentUserId);
//       setState(() {
//         memberClubsStream = stream; // Set the stream after fetching the data
//       });
//     } catch (e) {
//       print("Error fetching member clubs: $e");
//       setState(() {
//         memberClubsStream =
//             Stream.value([]); // Fallback to empty stream in case of error
//       });
//     }
//   }
//
//   Future<void> _createClub(String currentUserId, String clubName, String currentUserName, String clubDescription) async {
//     try {
//      await ClubsCollection().createNewClub(userId: currentUserId, clubName: clubName, clubCreator: currentUserName, clubDescription: clubDescription);
//
//       Fluttertoast.showToast(
//         msg: 'Club Created.',
//         toastLength: Toast.LENGTH_LONG,
//       );
//     } catch (e) {
//       Fluttertoast.showToast(
//         msg: 'Error creating club.',
//         toastLength: Toast.LENGTH_LONG,
//       );
//     }
//   }
//
//   void _showCreateClubDialog(BuildContext context) {
//     final TextEditingController nameController = TextEditingController();
//     final TextEditingController descriptionController = TextEditingController();
//
//     showDialog(
//       context: context,
//       builder: (BuildContext context) {
//         return AlertDialog(
//           title: const Text("Create New Club"),
//           content: SingleChildScrollView(
//             child: Column(
//               mainAxisSize: MainAxisSize.min,
//               children: [
//                 TextField(
//                   controller: nameController,
//                   decoration: const InputDecoration(
//                     labelText: "Club Name",
//                     border: OutlineInputBorder(),
//                   ),
//                 ),
//                 const SizedBox(height: 10),
//                 TextField(
//                   controller: descriptionController,
//                   decoration: const InputDecoration(
//                     labelText: "Club Description",
//                     border: OutlineInputBorder(),
//                   ),
//                   maxLines: 3,
//                 ),
//               ],
//             ),
//           ),
//           actions: [
//             TextButton(
//               onPressed: () {
//                 Navigator.of(context).pop(); // Close the dialog
//               },
//               child: const Text("Cancel"),
//             ),
//             ElevatedButton(
//               onPressed: () {
//                 final clubName = nameController.text.trim();
//                 final clubDescription = descriptionController.text.trim();
//
//                 if (clubName.isEmpty) {
//                   ScaffoldMessenger.of(context).showSnackBar(
//                     const SnackBar(content: Text("Club name is required!")),
//                   );
//                   return;
//                 }
//
//                 _createClub(currentUserId, clubName, currentUserName, clubDescription);
//                 Navigator.of(context).pop(); // Close the dialog
//               },
//               child: const Text("Create"),
//             ),
//           ],
//         );
//       },
//     );
//   }
//
//   // @override
//   // Widget build(BuildContext context) {
//   //   final theme = Theme.of(context);
//   //   return DefaultTabController(
//   //     length: 2,
//   //     child: CustomScaffold(
//   //       appBar: AppBar(
//   //         title: const Text('My Clubs'),
//   //         actions: [
//   //           IconButton(
//   //             icon: const Icon(Icons.group_add_rounded),
//   //             onPressed: () {
//   //               _showCreateClubDialog(context);
//   //             },
//   //           ),
//   //         ],
//   //         bottom: TabBar(
//   //           indicator: BoxDecoration(
//   //             borderRadius: const BorderRadius.only(
//   //               topLeft: Radius.circular(15),
//   //               topRight: Radius.circular(15),
//   //             ),
//   //             color: theme.colorScheme.primary,
//   //           ),
//   //           labelColor: theme.colorScheme.onPrimary,
//   //           unselectedLabelColor: theme.colorScheme.onSurface.withOpacity(0.6),
//   //           labelStyle: theme.textTheme.bodyLarge,
//   //           unselectedLabelStyle: theme.textTheme.bodyLarge,
//   //           indicatorSize: TabBarIndicatorSize.tab,
//   //           tabs: const [
//   //             Tab(child: Text("Memberships")),
//   //             Tab(child: Text("Administration")),
//   //           ],
//   //         ),
//   //       ),
//   //       body: TabBarView(
//   //         children: [
//   //           // Memberships Tab Content with Member Clubs
//   //           StreamBuilder<List<Club>>(
//   //             stream: memberClubsStream,
//   //             builder: (context, snapshot) {
//   //               if (snapshot.connectionState == ConnectionState.waiting) {
//   //                 return const Center(child: CircularProgressIndicator());
//   //               }
//   //
//   //               if (snapshot.hasError) {
//   //                 return Center(child: Text('Error: ${snapshot.error}'));
//   //               }
//   //
//   //               final clubs = snapshot.data ?? [];
//   //
//   //               if (clubs.isEmpty) {
//   //                 return const Center(
//   //                     child: Text('You are not a member of any clubs.'));
//   //               }
//   //
//   //               return ListView.builder(
//   //                 itemCount: clubs.length,
//   //                 itemBuilder: (context, index) {
//   //                   final club = clubs[index];
//   //                   return ListTile(
//   //                     title: Text(club.clubName),
//   //                     subtitle: Text(club.clubDescription),
//   //                   );
//   //                 },
//   //               );
//   //             },
//   //           ),
//   //           // Administration Tab Content with Create New Club Button
//   //           StreamBuilder<List<Club>>(
//   //             stream: adminClubsStream,
//   //             builder: (context, snapshot) {
//   //               if (snapshot.connectionState == ConnectionState.waiting) {
//   //                 return const Center(child: CircularProgressIndicator());
//   //               }
//   //
//   //               if (snapshot.hasError) {
//   //                 return Center(child: Text('Error: ${snapshot.error}'));
//   //               }
//   //
//   //               final clubs = snapshot.data ?? [];
//   //
//   //               if (clubs.isEmpty) {
//   //                 return const Center(child: Text('No clubs to manage.'));
//   //               }
//   //
//   //               return ListView.builder(
//   //                 itemCount: clubs.length,
//   //                 itemBuilder: (context, index) {
//   //                   final club = clubs[index];
//   //                   return ListTile(
//   //                     title: Text(club.clubName),
//   //                     subtitle: Text(club.clubDescription),
//   //                   );
//   //                 },
//   //               );
//   //             },
//   //           ),
//   //         ],
//   //       ),
//   //     ),
//   //   );
//   // }
//   //
//   //
//   @override
//   Widget build(BuildContext context) {
//     final theme = Theme.of(context);
//
//     return FutureBuilder<bool>(
//       future: _checkIfUserIsAdminOrMember(), // Check if user is an admin or a member
//       builder: (context, snapshot) {
//         if (snapshot.connectionState == ConnectionState.waiting) {
//           return const Center(child: CircularProgressIndicator());
//         }
//
//         if (snapshot.hasError) {
//           return Center(child: Text('Error: ${snapshot.error}'));
//         }
//
//         final isAdminOrMember = snapshot.data ?? false;
//
//         if (!isAdminOrMember) {
//           // Non-member view
//           return CustomScaffold(
//             appBar: AppBar(
//               title: const Text('My Clubs'),
//             ),
//             body: const Center(
//               child: Text('You are not a member of any clubs.'),
//             ),
//           );
//         }
//
//         final isAdmin = snapshot.data!;
//
//         return DefaultTabController(
//           length: isAdmin ? 2 : 1, // Show both tabs for admins, one tab for members
//           child: CustomScaffold(
//             appBar: AppBar(
//               title: const Text('My Clubs'),
//               actions: [
//                 if (isAdmin) // Only admins can create clubs
//                   IconButton(
//                     icon: const Icon(Icons.group_add_rounded),
//                     onPressed: () {
//                       _showCreateClubDialog(context);
//                     },
//                   ),
//               ],
//               bottom: isAdmin
//                   ? TabBar(
//                 indicator: BoxDecoration(
//                   borderRadius: const BorderRadius.only(
//                     topLeft: Radius.circular(15),
//                     topRight: Radius.circular(15),
//                   ),
//                   color: theme.colorScheme.primary,
//                 ),
//                 labelColor: theme.colorScheme.onPrimary,
//                 unselectedLabelColor:
//                 theme.colorScheme.onSurface.withOpacity(0.6),
//                 labelStyle: theme.textTheme.bodyLarge,
//                 unselectedLabelStyle: theme.textTheme.bodyLarge,
//                 indicatorSize: TabBarIndicatorSize.tab,
//                 tabs: const [
//                   Tab(child: Text("Memberships")),
//                   Tab(child: Text("Administration")),
//                 ],
//               )
//                   : null,
//             ),
//             body: isAdmin
//                 ? TabBarView(
//               children: [
//                 _buildMembershipsTab(),
//                 _buildAdministrationTab(),
//               ],
//             )
//                 : _buildMembershipsTab(),
//           ),
//         );
//       },
//     );
//   }
//
// // Helper Method to Check Admin or Member Status
//   Future<bool> _checkIfUserIsAdminOrMember() async {
//     try {
//       method to check if current user's user role is 'admin' or'student' or'clubmember' by using getcurrentuserdetails method from userscollection class
//   }
//
// // Memberships Tab Content
//   Widget _buildMembershipsTab() {
//     return StreamBuilder<List<Club>>(
//       stream: memberClubsStream,
//       builder: (context, snapshot) {
//         if (snapshot.connectionState == ConnectionState.waiting) {
//           return const Center(child: CircularProgressIndicator());
//         }
//
//         if (snapshot.hasError) {
//           return Center(child: Text('Error: ${snapshot.error}'));
//         }
//
//         final clubs = snapshot.data ?? [];
//
//         if (clubs.isEmpty) {
//           return const Center(
//               child: Text('You are not a member of any clubs.'));
//         }
//
//         return ListView.builder(
//           itemCount: clubs.length,
//           itemBuilder: (context, index) {
//             final club = clubs[index];
//             return ListTile(
//               title: Text(club.clubName),
//               subtitle: Text(club.clubDescription),
//             );
//           },
//         );
//       },
//     );
//   }
//
// // Administration Tab Content
//   Widget _buildAdministrationTab() {
//     return StreamBuilder<List<Club>>(
//       stream: adminClubsStream,
//       builder: (context, snapshot) {
//         if (snapshot.connectionState == ConnectionState.waiting) {
//           return const Center(child: CircularProgressIndicator());
//         }
//
//         if (snapshot.hasError) {
//           return Center(child: Text('Error: ${snapshot.error}'));
//         }
//
//         final clubs = snapshot.data ?? [];
//
//         if (clubs.isEmpty) {
//           return const Center(child: Text('No clubs to manage.'));
//         }
//
//         return ListView.builder(
//           itemCount: clubs.length,
//           itemBuilder: (context, index) {
//             final club = clubs[index];
//             return ListTile(
//               title: Text(club.clubName),
//               subtitle: Text(club.clubDescription),
//             );
//           },
//         );
//       },
//     );
//   }
//
// }

class MyClubsPage extends StatefulWidget {
  const MyClubsPage({Key? key}) : super(key: key);

  @override
  State<MyClubsPage> createState() => _MyClubsPageState();
}

class _MyClubsPageState extends State<MyClubsPage> {
  final ClubsCollection clubsCollection = ClubsCollection();
  final UsersCollection usersCollection = UsersCollection();

  late String currentUserId;
  late String currentUserName;
  late Stream<List<Club>> adminClubsStream;
  late Stream<List<Club>> memberClubsStream;

  @override
  void initState() {
    super.initState();
    _initializeUserDetails();
  }

  Future<void> _initializeUserDetails() async {
    try {
      final userDetails = await usersCollection.getCurrentUserDetails();
      setState(() {
        currentUserId = userDetails['userId']!;
        currentUserName = userDetails['username']!;
      });

      // Fetch admin and member clubs once user details are initialized
      _initializeAdminClubsStream();
      _initializeMemberClubsStream();
    } catch (e) {
      print("Error initializing user details: $e");
      Fluttertoast.showToast(
        msg: "Failed to load user details. Please try again later.",
        toastLength: Toast.LENGTH_LONG,
      );
    }
  }

  Future<void> _initializeAdminClubsStream() async {
    try {
      // Get the admin clubs stream
      final stream = ClubsCollection().getAdminClubs(currentUserId);
      setState(() {
        adminClubsStream = stream; // Set the stream after fetching the data
      });
    } catch (e) {
      print("Error fetching admin clubs: $e");
      setState(() {
        adminClubsStream =
            Stream.value([]); // Fallback to empty stream in case of error
      });
    }
  }

  Future<void> _initializeMemberClubsStream() async {
    try {
      // Get all clubs the user is a member of, excluding the admin ones
      final stream = ClubsCollection().getMemberClubs(currentUserId);
      setState(() {
        memberClubsStream = stream; // Set the stream after fetching the data
      });
    } catch (e) {
      print("Error fetching member clubs: $e");
      setState(() {
        memberClubsStream =
            Stream.value([]); // Fallback to empty stream in case of error
      });
    }
  }
//   void _initializeAdminClubsStream() {
//     adminClubsStream = clubsCollection.getAdminClubs(currentUserId);
//   }
//
//   void _initializeMemberClubsStream() {
//     memberClubsStream = clubsCollection.getMemberClubs(currentUserId);
//   }

  Future<bool> _checkIfUserIsAdminOrMember() async {
    try {
      final userDetails = await usersCollection.getCurrentUserDetails();
      final userRole = userDetails['userRole'];

      // Check if the user is an admin or club member
      return userRole == 'admin' || userRole == 'clubMember';
    } catch (e) {
      print("Error checking user role: $e");
      return false; // Default to non-member if there's an error
    }
  }

  Future<void> _createClub(
      String clubName, String clubDescription) async {
    try {
      await clubsCollection.createNewClub(
        userId: currentUserId,
        userName: currentUserName,
        clubName: clubName,
        clubCreator: currentUserName,
        clubDescription: clubDescription,
      );

      Fluttertoast.showToast(msg: 'Club Created.');
    } catch (e) {
      Fluttertoast.showToast(msg: 'Error creating club: $e');
    }
  }

  void _showCreateClubDialog(BuildContext context) {
    final TextEditingController nameController = TextEditingController();
    final TextEditingController descriptionController = TextEditingController();

    showDialog(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          title: const Text("Create New Club"),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: nameController,
                  decoration: const InputDecoration(
                    labelText: "Club Name",
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: descriptionController,
                  decoration: const InputDecoration(
                    labelText: "Club Description",
                    border: OutlineInputBorder(),
                  ),
                  maxLines: 3,
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.of(context).pop();
              },
              child: const Text("Cancel"),
            ),
            ElevatedButton(
              onPressed: () {
                final clubName = nameController.text.trim();
                final clubDescription = descriptionController.text.trim();

                if (clubName.isEmpty) {
                  Fluttertoast.showToast(
                    msg: "Club name is required!",
                  );
                  return;
                }

                _createClub(clubName, clubDescription);
                Navigator.of(context).pop();
              },
              child: const Text("Create"),
            ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return FutureBuilder<bool>(
      future: _checkIfUserIsAdminOrMember(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }

        if (snapshot.hasError) {
          return Center(child: Text('Error: ${snapshot.error}'));
        }

        final isAdminOrMember = snapshot.data ?? false;

        if (!isAdminOrMember) {
          return CustomScaffold(
            appBar: AppBar(
              title: const Text('My Clubs'),
              actions: [
                IconButton(
                  icon: const Icon(Icons.group_add_rounded),
                  onPressed: () {
                    _showCreateClubDialog(context);
                  },
                ),
              ],
            ),
            body: const Center(
              child: Text('You are not a member of any clubs.'),
            ),
          );
        }

        return DefaultTabController(
          length: 2,
          child: CustomScaffold(
            appBar: AppBar(
              title: const Text('My Clubs'),
              actions: [
                IconButton(
                  icon: const Icon(Icons.group_add_rounded),
                  onPressed: () {
                    _showCreateClubDialog(context);
                  },
                ),
              ],
              bottom: TabBar(
                indicator: BoxDecoration(
                  borderRadius: BorderRadius.circular(15),
                  color: theme.colorScheme.primary,
                ),
                tabs: const [
                  Tab(text: "Memberships"),
                  Tab(text: "Administration"),
                ],
              ),
            ),
            body: TabBarView(
              children: [
                _buildMembershipsTab(),
                _buildAdministrationTab(),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildMembershipsTab() {
    return StreamBuilder<List<Club>>(
      stream: memberClubsStream,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }

        if (snapshot.hasError) {
          return Center(child: Text('Error: ${snapshot.error}'));
        }

        final clubs = snapshot.data ?? [];

        if (clubs.isEmpty) {
          return const Center(child: Text('You are not a member of any clubs.'));
        }

        return ListView.builder(
          itemCount: clubs.length,
          itemBuilder: (context, index) {
            final club = clubs[index];
            return ListTile(
              title: Text(club.clubName),
              subtitle: Text(club.clubDescription),
            );
          },
        );
      },
    );
  }

  Widget _buildAdministrationTab() {
    return StreamBuilder<List<Club>>(
      stream: adminClubsStream,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }

        if (snapshot.hasError) {
          return Center(child: Text('Error: ${snapshot.error}'));
        }

        final clubs = snapshot.data ?? [];

        if (clubs.isEmpty) {
          return const Center(child: Text('No clubs to manage.'));
        }

        return ListView.builder(
          itemCount: clubs.length,
          itemBuilder: (context, index) {
            final club = clubs[index];
            return ListTile(
              title: Text(club.clubName),
              subtitle: Text(club.clubDescription),
            );
          },
        );
      },
    );
  }
}
