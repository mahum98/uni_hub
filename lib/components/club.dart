import 'package:cloud_firestore/cloud_firestore.dart';
import 'club_member.dart';

class Club {
  final String clubID;
  final String clubName;
  final String clubCreator;
  final String clubDescription;
  final int memberCount;
  final DateTime createdAt;

  Club({
    required this.clubID,
    required this.clubName,
    required this.clubCreator,
    required this.clubDescription,
    required this.memberCount,
    required this.createdAt,
  });

  /// Factory constructor to create a Club instance from Firestore data
  factory Club.fromFirestore(Map<String, dynamic> data, String clubID) {
    return Club(
      clubID: clubID,
      clubName: data['clubName'] ?? '',
      clubCreator: data['clubCreator'] ?? '',
      clubDescription: data['clubDescription'] ?? '',
      memberCount: data['memberCount'] ?? 0,
      createdAt: (data['createdAt'] as Timestamp).toDate(),
    );
  }

  /// Converts a Club instance to a Firestore-compatible map
  Map<String, dynamic> toFirestore() {
    return {
      'clubName': clubName,
      'clubCreator': clubCreator,
      'clubDescription': clubDescription,
      'memberCount': memberCount,
      'createdAt': Timestamp.fromDate(createdAt),
    };
  }
}
class ClubsCollection {
  final CollectionReference clubsCollection =
  FirebaseFirestore.instance.collection('clubs');

  /// Fetch a club's data including details and members
  Future<Map<String, dynamic>?> getClubData(String clubID) async {
    try {
      // Get the club's document from the clubs collection
      DocumentSnapshot clubDoc = await clubsCollection.doc(clubID).get();

      if (clubDoc.exists) {
        // Get the club's data
        Map<String, dynamic> clubData = clubDoc.data() as Map<String, dynamic>;

        // Fetch the members from the 'members' subcollection
        CollectionReference membersRef =
        clubsCollection.doc(clubID).collection('members');
        QuerySnapshot membersSnapshot = await membersRef.get();

        // Create a list of members
        List<Map<String, dynamic>> members = [];
        for (var member in membersSnapshot.docs) {
          members.add(member.data() as Map<String, dynamic>);
        }

        // Add members and club data into a map and return
        clubData['members'] = members;
        return clubData;
      } else {
        print('Club not found.');
        return null;
      }
    } catch (e) {
      print('Error fetching club data: $e');
      return null;
    }
  }


  /// Create a new club
  Future<void> createNewClub({
    required String clubName,
    required String clubCreator,
    required String clubDescription,
  }) async {
    try {
      DocumentReference clubRef = clubsCollection.doc();
      String clubID = clubRef.id;

      DateTime createdAt = DateTime.now();

      Club newClub = Club(
        clubID: clubID,
        clubName: clubName,
        clubCreator: clubCreator,
        clubDescription: clubDescription,
        memberCount: 1,
        createdAt: createdAt,
      );

      // Add the club to the clubs collection
      await clubRef.set(newClub.toFirestore());

      // Add the creator as the first admin member
      DocumentReference memberRef =
      clubRef.collection('members').doc(clubCreator);
      await memberRef.set({
        'userName': '', // You can fetch and provide the user's name here
        'role': 'admin',
        'joinedAt': FieldValue.serverTimestamp(),
      });

      print('Club "$clubName" created successfully.');
    } catch (e) {
      print('Error creating new club: $e');
    }
  }

  /// Delete a club
  Future<void> deleteClub(String clubID) async {
    try {
      // Delete all members of the club
      CollectionReference membersRef =
      clubsCollection.doc(clubID).collection('members');
      QuerySnapshot membersSnapshot = await membersRef.get();
      for (var member in membersSnapshot.docs) {
        await member.reference.delete();
      }

      // Delete the club document
      await clubsCollection.doc(clubID).delete();

      print('Club with ID $clubID deleted successfully.');
    } catch (e) {
      print('Error deleting club: $e');
    }
  }

  /// Search clubs by name
  Future<List<Club>> searchByClubName(String query) async {
    List<Club> clubs = [];
    try {
      QuerySnapshot snapshot = await clubsCollection
          .where('clubName', isGreaterThanOrEqualTo: query)
          .where('clubName', isLessThanOrEqualTo: query + '\uf8ff')
          .get();

      for (var doc in snapshot.docs) {
        // Using the Club model to ensure consistent data handling
        clubs.add(
          Club.fromFirestore(doc.data() as Map<String, dynamic>, doc.id),
        );
      }
    } catch (e) {
      print('Error searching for clubs: $e');
    }
    return clubs;
  }
}
