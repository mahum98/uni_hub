//
// import 'package:cloud_firestore/cloud_firestore.dart';
// // RegisteredUser subcollection model
// class RegisteredUser {
//   final bool isMember;
//   final Timestamp registeredAt;
//   final String userID;
//   final String userName;
//
//   RegisteredUser({
//     required this.isMember,
//     required this.registeredAt,
//     required this.userID,
//     required this.userName,
//   });
//
//   /// Factory method to create a RegisteredUser object from Firestore
//   factory RegisteredUser.fromFirestore(DocumentSnapshot doc) {
//     final data = doc.data() as Map<String, dynamic>;
//     return RegisteredUser(
//       isMember: data['isMember'] ?? false,
//       registeredAt: data['registeredAt'] ?? Timestamp.now(),
//       userID: data['userID'] ?? '',
//       userName: data['userName'] ?? '',
//     );
//   }
//
//   /// Convert RegisteredUser object to a Map for Firestore
//   Map<String, dynamic> toMap() {
//     return {
//       'isMember': isMember,
//       'registeredAt': registeredAt,
//       'userID': userID,
//       'userName': userName,
//     };
//   }
// }
//
// class RegisteredUsersCollection {
//   final CollectionReference eventsCollection =
//   FirebaseFirestore.instance.collection('events');
//
//   /// Add a Registered User to an Event
//   Future<void> addRegisteredUser({
//     required String eventID,
//     required String userID,
//     required String userName,
//     required bool isMember,
//   }) async {
//     try {
//       DocumentReference registeredUsersRef =
//       eventsCollection.doc(eventID).collection('registeredUsers').doc(userID);
//
//       // Add registered user
//       await registeredUsersRef.set({
//         'userID': userID,
//         'userName': userName,
//         'isMember': isMember,
//         'registeredAt': FieldValue.serverTimestamp(),
//       });
//
//       print('User $userID registered successfully for event $eventID.');
//     } catch (e) {
//       print('Error adding registered user: $e');
//     }
//   }
//
//   // Remove Registered User from an Event
//   Future<void> removeRegisteredUser({
//     required String eventID,
//     required String userID,
//   }) async {
//     try {
//       DocumentReference registeredUsersRef =
//       eventsCollection.doc(eventID).collection('registeredUsers').doc(userID);
//
//       // Remove the user document
//       await registeredUsersRef.delete();
//
//       print('User $userID removed successfully from event $eventID.');
//     } catch (e) {
//       print('Error removing registered user: $e');
//     }
//   }
//
//   /// Search Registered Users by Name
//   Future<List<Map<String, dynamic>>> searchRegisteredUsers({
//     required String eventID,
//     required String query,
//   }) async {
//     List<Map<String, dynamic>> users = [];
//     try {
//       QuerySnapshot snapshot = await eventsCollection
//           .doc(eventID)
//           .collection('registeredUsers')
//           .where('userName', isGreaterThanOrEqualTo: query)
//           .where('userName', isLessThanOrEqualTo: query + '\uf8ff')
//           .get();
//
//       for (var doc in snapshot.docs) {
//         users.add(doc.data() as Map<String, dynamic>);
//       }
//
//       print('Found ${users.length} registered users for query "$query".');
//     } catch (e) {
//       print('Error searching for registered users: $e');
//     }
//     return users;
//   }
//
//   /// Fetch All Registered Users for an Event
//   Future<List<Map<String, dynamic>>> getAllRegisteredUsers(String eventID) async {
//     List<Map<String, dynamic>> users = [];
//     try {
//       QuerySnapshot snapshot = await eventsCollection
//           .doc(eventID)
//           .collection('registeredUsers')
//           .get();
//
//       for (var doc in snapshot.docs) {
//         users.add(doc.data() as Map<String, dynamic>);
//       }
//
//       print('Fetched ${users.length} registered users for event $eventID.');
//     } catch (e) {
//       print('Error fetching registered users: $e');
//     }
//     return users;
//   }
// }
// // void main() async {
// //   RegisteredUsersCollection registeredUsers = RegisteredUsersCollection();
// //
// //   // Add a user to an event
// //   await registeredUsers.addRegisteredUser(
// //     eventID: 'fQC1n0Tr1YHEfWCOis5v',
// //     userID: 'user123',
// //     userName: 'John Doe',
// //     isMember: true,
// //   );
// //
// //   // Remove a user from an event
// //   await registeredUsers.removeRegisteredUser(
// //     eventID: 'fQC1n0Tr1YHEfWCOis5v',
// //     userID: 'user123',
// //   );
// //
// //   // Search registered users
// //   List<Map<String, dynamic>> foundUsers = await registeredUsers.searchRegisteredUsers(
// //     eventID: 'fQC1n0Tr1YHEfWCOis5v',
// //     query: 'John',
// //   );
// //
// //   print('Found Users: $foundUsers');
// //
// //   // Get all registered users
// //   List<Map<String, dynamic>> allUsers = await registeredUsers.getAllRegisteredUsers(
// //     eventID: 'fQC1n0Tr1YHEfWCOis5v',
// //   );
// //
// //   print('All Registered Users: $allUsers');
// // }
