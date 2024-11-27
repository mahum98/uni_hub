import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:uni_hub/clubs/club.dart';
import 'package:uni_hub/components/user.dart';

class ClubMember {
  final String userID;
  final String userName;
  final String role; // "admin" or "member"
  final DateTime joinedAt;

  ClubMember({
    required this.userID,
    required this.userName,
    required this.role,
    required this.joinedAt,
  });

  /// Factory constructor to create a ClubMember instance from Firestore data
  factory ClubMember.fromFirestore(Map<String, dynamic> data, String userID) {
    return ClubMember(
      userID: userID,
      userName: data['userName'] ?? '',
      role: data['role'] ?? 'member',
      joinedAt: data['joinedAt'] != null && data['joinedAt'] is Timestamp
          ? (data['joinedAt'] as Timestamp).toDate()
          : DateTime.now(),
    );
  }

  /// Converts a ClubMember instance to a Firestore-compatible map
  Map<String, dynamic> toFirestore() {
    return {
      'userID': userID,
      'userName': userName,
      'role': role,
      'joinedAt': Timestamp.fromDate(joinedAt),
    };
  }
}


class ClubMembersCollection {
  final CollectionReference clubsCollection = FirebaseFirestore.instance.collection('clubs');

  /// Check if a user is already a member of the club
  Future<bool> isUserInClub(String userID, String clubID) async {
    DocumentSnapshot memberDoc = await clubsCollection
        .doc(clubID)
        .collection('clubMembers')
        .doc(userID)
        .get();
    return memberDoc.exists;
  }

  /// Get a stream of clubs the user is a member of
  Stream<List<Club>> getMemberClubs(String userID) {
    return clubsCollection.snapshots().asyncMap((snapshot) async {
      List<Club> memberClubs = [];
      for (var doc in snapshot.docs) {
        final memberDoc = await doc.reference
            .collection('clubMembers')
            .doc(userID)
            .get();
        if (memberDoc.exists) {
          memberClubs.add(Club.fromFirestore(doc.data() as Map<String, dynamic>, doc.id));
        }
      }
      return memberClubs;
    });
  }

  /// Get a stream of clubs where the user is an admin
  Stream<List<Club>> getAdminClubs(String userID) {
    return clubsCollection.snapshots().asyncMap((snapshot) async {
      List<Club> adminClubs = [];
      for (var doc in snapshot.docs) {
        final memberDoc = await doc.reference
            .collection('clubMembers')
            .doc(userID)
            .get();
        if (memberDoc.exists &&
            (memberDoc.data() as Map<String, dynamic>)['role'] == 'admin') {
          adminClubs.add(Club.fromFirestore(doc.data() as Map<String, dynamic>, doc.id));
        }
      }
      return adminClubs;
    });
  }

  /// Add a user to a club
  Future<void> addUserToClub({
    required String userID,
    required String clubID,
    required String userName,
  }) async {
    try {
      if (await isUserInClub(userID, clubID)) {
        print("User $userID is already a member of club $clubID.");
        return;
      }

      DocumentReference clubRef = clubsCollection.doc(clubID);
      DocumentReference memberRef = clubRef.collection('clubMembers').doc(userID);

      // Add the user to the club's members subcollection
      await memberRef.set({
        'memberName': userName,
        'role': 'member',
        'joinedAt': FieldValue.serverTimestamp(),
      });

      // Increment the club's member count
      await clubRef.update({
        'memberCount': FieldValue.increment(1),
      });

      print("User $userID added to club $clubID as member successfully.");
    } catch (e) {
      print("Error adding user to club: $e");
    }
  }

  /// Remove a user from a club
  Future<void> removeUserFromClub({
    required String userID,
    required String clubID,
  }) async {
    try {
      if (!await isUserInClub(userID, clubID)) {
        print("User $userID is not a member of club $clubID.");
        return;
      }

      DocumentReference clubRef = clubsCollection.doc(clubID);
      DocumentReference memberRef = clubRef.collection('clubMembers').doc(userID);

      // Remove the user from the club's members subcollection
      await memberRef.delete();

      // Decrement the club's member count
      await clubRef.update({
        'memberCount': FieldValue.increment(-1),
      });

      print("User $userID removed from club $clubID successfully.");
    } catch (e) {
      print("Error removing user from club: $e");
    }
  }

  /// Change the role of a user in a club
  Future<void> changeUserRole({
    required String userID,
    required String clubID,
    required String newRole,
  }) async {
    if (!['admin', 'member'].contains(newRole)) {
      throw ArgumentError("Invalid role: $newRole");
    }

    try {
      DocumentReference memberRef =
      clubsCollection.doc(clubID).collection('clubMembers').doc(userID);

      // Update the user's role
      await memberRef.update({'role': newRole});

      print("User $userID's role updated to $newRole in club $clubID.");
    } catch (e) {
      print("Error changing user role in club: $e");
    }
  }

  /// Fetch all members of a club
  Future<List<ClubMember>> fetchClubMembers(String clubID) async {
    try {
      QuerySnapshot membersSnapshot = await clubsCollection
          .doc(clubID)
          .collection('clubMembers')
          .get();

      List<ClubMember> members = membersSnapshot.docs.map((doc) {
        return ClubMember.fromFirestore(doc.data() as Map<String, dynamic>, doc.id);
      }).toList();

      print("Fetched ${members.length} members from club $clubID.");
      return members;
    } catch (e) {
      print("Error fetching members for club $clubID: $e");
      return [];
    }
  }
}
