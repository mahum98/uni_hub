import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:uni_hub/components/club_member.dart';
import 'package:uni_hub/components/user.dart';

class Club {
  final String clubID;
  final String clubName;
  final String clubCreatorId;
  final String clubDescription;
  final DateTime createdAt;

  Club({
    required this.clubID,
    required this.clubName,
    required this.clubCreatorId,
    required this.clubDescription,
    required this.createdAt,
  });

  factory Club.fromFirestore(Map<String, dynamic> data, String clubID) {
    return Club(
      clubID: clubID,
      clubName: data['clubName'] ?? 'Unknown Club',
      clubCreatorID: data['clubCreatorId'] ?? 'Unknown Creator',
      clubDescription: data['clubDescription'] ?? 'No description available',
      createdAt: (data['createdAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
    );
  }

  /// Converts a Club instance to a Firestore-compatible map
  Map<String, dynamic> toFirestore() {
    return {
      'clubName': clubName,
      'clubCreatorID': clubCreatorID,
      'clubDescription': clubDescription,
      'createdAt': Timestamp.fromDate(createdAt),
    };
  }
}

class ClubsCollection {
  final CollectionReference clubsCollection =
      FirebaseFirestore.instance.collection('clubs');

  Future<Map<String, dynamic>?> getClubData(String clubID) async {
    try {
      DocumentSnapshot clubDoc = await clubsCollection.doc(clubID).get();

      if (clubDoc.exists) {
        // Fetch member count from the subcollection
        QuerySnapshot membersSnapshot =
            await clubsCollection.doc(clubID).collection('clubMembers').get();

        // Add member count to the club data
        Map<String, dynamic> clubData = clubDoc.data() as Map<String, dynamic>;
        clubData['memberCount'] = membersSnapshot.size; // Count documents

        print('Club document with member count: $clubData'); // Debug print
        return clubData;
      } else {
        print('Club not found for ID: $clubID');
      }
    } catch (e) {
      print('Error fetching club data: $e');
    }
    return null;
  }

  Future<void> createNewClub({
    required String userId,
    required String userName,
    required String clubName,
    required String clubCreatorID,
    required String clubDescription,
  }) async {
    try {
      // Create a new club document reference
      DocumentReference clubRef = clubsCollection.doc();
      String clubID = clubRef.id;

      // Get the current time for the `createdAt` field
      DateTime createdAt = DateTime.now();

      // Create a new club object
      Club newClub = Club(
        clubID: clubID,
        clubName: clubName,
        clubCreatorID: clubCreatorID,
        clubDescription: clubDescription,
        createdAt: createdAt,
      );

      // Add the club to the Firestore `clubs` collection
      await clubRef.set(newClub.toFirestore());

      // Use ClubMembersCollection to add the creator as the first member with 'admin' role
      await ClubMembersCollection().addUserToClub(
        userID: userId,
        clubID: clubID,
        userName: userName,
      );

      // After adding the user, change their role to 'admin'
      await ClubMembersCollection().changeUserRole(
        userID: userId,
        clubID: clubID,
        newRole: 'admin',
      );

      // Optionally, update the user role to 'admin' in the UsersCollection (if needed)
      await UsersCollection().updateUserRoleToAdmin(userId);

      print(
          'Club "$clubName" created successfully with first member as admin!');
    } catch (e) {
      print('Error creating new club: $e');
    }
  }

  Future<void> assignClubAdmin(String userId, String clubId) async {
    // Assign club admin in the clubs collection
    await FirebaseFirestore.instance.collection('clubs').doc(clubId).update({
      'adminId': userId,
    });

    // Update user's role in the users collection
    await FirebaseFirestore.instance.collection('users').doc(userId).update({
      'role': 'club admin',
    });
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

  Stream<List<Club>> getAdminClubs(String userId) {
    return FirebaseFirestore.instance
        .collection('clubs')
        .snapshots()
        .asyncMap((snapshot) async {
      final clubs = <Club>[];
      for (var doc in snapshot.docs) {
        final members = await doc.reference.collection('clubMembers').get();
        final isAdmin = members.docs.any((member) {
          final data = member.data();
          return data['role'] == 'admin' && data['userId'] == userId;
        });
        if (isAdmin) {
          // Pass both doc.data() and the clubID (doc.id) to the fromFirestore method
          clubs.add(
              Club.fromFirestore(doc.data() as Map<String, dynamic>, doc.id));
        }
      }
      return clubs;
    });
  }

  Stream<List<Club>> getMemberClubs(String userId) {
    return FirebaseFirestore.instance
        .collection('clubs')
        .snapshots()
        .asyncMap((snapshot) async {
      final clubs = <Club>[];
      for (var doc in snapshot.docs) {
        final members = await doc.reference.collection('clubMembers').get();
        final isMember = members.docs.any((member) {
          final data = member.data();
          return data['role'] == 'member' && data['userId'] != userId;
        });
        if (isMember) {
          // Pass both doc.data() and the clubID (doc.id) to the fromFirestore method
          clubs.add(Club.fromFirestore(doc.data() as Map<String, dynamic>, doc.id));
      'clubCreatorId': clubCreatorId,

      FirebaseFirestore.instance.collection('clubs');
        QuerySnapshot membersSnapshot =
            await clubsCollection.doc(clubID).collection('clubMembers').get();
  /// Create a new club
    required String clubCreatorId,
        clubCreatorId: clubCreatorId,
      // Add the creator as the first admin member with auto-generated ID
      DocumentReference memberRef =
          await clubRef.collection('clubMembers').add({
        'userName': userName,
        'role': 'admin',
        'joinedAt': FieldValue.serverTimestamp(),
      });
      // Update the user role to 'admin'
      print(
          'Club "$clubName" created successfully with first member ID: ${memberRef.id}');
          clubsCollection.doc(clubID).collection('members');
          clubs.add(
              Club.fromFirestore(doc.data() as Map<String, dynamic>, doc.id));

          clubs.add(
              Club.fromFirestore(doc.data() as Map<String, dynamic>, doc.id));
        }
      }
      return clubs;
    });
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
