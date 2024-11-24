import 'package:cloud_firestore/cloud_firestore.dart';

class Club {
  final String clubID;
  final String clubName;
  final String clubCreator;
  final String clubDescription;
  final List<String> clubAdmins;
  final int memberCount;
  final DateTime createdAt;

  Club({
    required this.clubID,
    required this.clubName,
    required this.clubCreator,
    required this.clubDescription,
    this.clubAdmins = const [],
    this.memberCount = 0,
    required this.createdAt,
  });

  factory Club.fromFirestore(Map<String, dynamic> data) {
    return Club(
      clubID: data['clubID'] ?? '',
      clubName: data['clubName'] ?? '',
      clubCreator: data['clubCreator'] ?? '',
      clubDescription: data['clubDescription'] ?? '',
      clubAdmins: List<String>.from(data['clubAdmins'] ?? []),
      memberCount: data['memberCount'] ?? 0,
      createdAt: (data['createdAt'] as Timestamp).toDate(),
    );
  }

  Map<String, dynamic> toFirestore() {
    return {
      'clubID': clubID,
      'clubName': clubName,
      'clubCreator': clubCreator,
      'clubDescription': clubDescription,
      'clubAdmins': clubAdmins,
      'memberCount': memberCount,
      'createdAt': createdAt,
    };
  }
}
class ClubsCollection {
  final CollectionReference clubsCollection =
  FirebaseFirestore.instance.collection('clubs');

  // Create a new club
  Future<void> createNewClub({
    required String clubName,
    required String clubCreator,
    String clubDescription = '',
    List<String> clubAdmins = const [],
  }) async {
    try {
      DocumentReference clubRef = clubsCollection.doc();
      String clubID = clubRef.id;

      DateTime createdAt = DateTime.now();

      List<String> admins = [...clubAdmins];
      if (!admins.contains(clubCreator)) {
        admins.add(clubCreator);
      }

      Club newClub = Club(
        clubID: clubID,
        clubName: clubName,
        clubCreator: clubCreator,
        clubDescription: clubDescription,
        clubAdmins: admins,
        memberCount: 1,
        createdAt: createdAt,
      );

      await clubRef.set(newClub.toFirestore());
      print('Club "$clubName" created successfully.');
    } catch (e) {
      print('Error creating new club: $e');
    }
  }

  // Delete a club
  Future<void> deleteClub(String clubID) async {
    try {
      await clubsCollection.doc(clubID).delete();
      print('Club with ID $clubID deleted successfully.');
    } catch (e) {
      print('Error deleting club: $e');
    }
  }

  // Search clubs by name
  Future<List<Map<String, dynamic>>> searchByClubName(String query) async {
    List<Map<String, dynamic>> clubs = [];
    try {
      QuerySnapshot snapshot = await clubsCollection
          .where('clubName', isGreaterThanOrEqualTo: query)
          .where('clubName', isLessThanOrEqualTo: query + '\uf8ff')
          .get();

      for (var doc in snapshot.docs) {
        clubs.add({
          'clubID': doc.id,
          'clubName': doc['clubName'] ?? 'Unknown Club', // Default value
          'clubDescription': doc['clubDescription'] ??
              'No description provided.',
          'memberCount': doc['memberCount'] ?? 0,
          'createdAt': (doc['createdAt'] as Timestamp?)?.toDate() ??
              DateTime.now(),
        });
      }
    } catch (e) {
      print('Error searching for clubs: $e');
    }
    return clubs;
  }
}
  class ClubMembership {
  final CollectionReference usersCollection =
  FirebaseFirestore.instance.collection('users');
  final CollectionReference clubsCollection =
  FirebaseFirestore.instance.collection('clubs');

  // Add a user to a club
  Future<void> addUserToClub(String userID, String clubID) async {
    try {
      DocumentReference userRef = usersCollection.doc(userID);

      await userRef.update({
        'clubsJoined': FieldValue.arrayUnion([clubID]),
      });

      await clubsCollection.doc(clubID).update({
        'memberCount': FieldValue.increment(1),
      });

      print("User $userID added to club $clubID successfully.");
    } catch (e) {
      print("Error adding user to club: $e");
    }
  }

  // Remove a user from a club
  Future<void> removeUserFromClub(String userID, String clubID) async {
    try {
      DocumentReference userRef = usersCollection.doc(userID);

      await userRef.update({
        'clubsJoined': FieldValue.arrayRemove([clubID]),
      });

      await clubsCollection.doc(clubID).update({
        'memberCount': FieldValue.increment(-1),
      });

      print("User $userID removed from club $clubID successfully.");
    } catch (e) {
      print("Error removing user from club: $e");
    }
  }
}
