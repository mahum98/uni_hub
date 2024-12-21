import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:uni_hub/components/announcement.dart';
import 'package:uni_hub/components/chat.dart';
import 'package:uni_hub/components/user.dart';
import 'package:rxdart/rxdart.dart';

class Club {
  final String clubID;
  final String clubName;
  final String clubCreatorId;
  final String clubDescription;
  final DateTime createdAt;
  final int memberCount;
  final String clubImageUrl;
  final bool? isPublic;

  Club(
      {required this.clubID,
      required this.clubName,
      required this.clubCreatorId,
      required this.clubDescription,
      required this.createdAt,
      required this.memberCount,
      required this.clubImageUrl,
      required this.isPublic});

  factory Club.fromFirestore(Map<String, dynamic> data, String clubID) {
    DateTime parsedDate;

    if (data['createdAt'] is Timestamp) {
      // If it's a Firestore Timestamp, convert it to DateTime
      parsedDate = (data['createdAt'] as Timestamp).toDate();
    } else if (data['createdAt'] is DateTime) {
      // If it's already a DateTime, use it directly
      parsedDate = data['createdAt'] as DateTime;
    } else if (data['createdAt'] is String) {
      // If it's a String, try parsing it
      try {
        parsedDate = DateTime.parse(data['createdAt']);
      } catch (e) {
        print('Failed to parse createdAt string: $e');
        parsedDate = DateTime.now(); // Fallback to current time
      }
    } else {
      // Fallback for unexpected formats
      print('Unexpected format for createdAt: ${data['createdAt']}');
      parsedDate = DateTime.now();
    }

    return Club(
      clubID: clubID,
      clubName: data['clubName'] ?? 'Unknown Club',
      clubCreatorId: data['clubCreatorId'] ?? 'Unknown Creator',
      clubDescription: data['clubDescription'] ?? 'No description available',
      createdAt: parsedDate,
      memberCount: data['memberCount'] ?? 0,
      clubImageUrl: data['clubImageUrl'] ??
          "https://placeholder.com/default-club-image.png",
      isPublic: data['isPublic'] ?? false,
    );
  }

  /// Converts a Club instance to a Firestore-compatible map
  Map<String, dynamic> toFirestore() {
    return {
      'clubName': clubName,
      'clubCreatorId': clubCreatorId,
      'clubDescription': clubDescription,
      'createdAt': Timestamp.fromDate(createdAt),
      'memberCount': memberCount,
      'clubImageUrl': clubImageUrl,
      'isPublic': false,
    };
  }
}

class ClubsCollection {
  final CollectionReference clubsCollection =
      FirebaseFirestore.instance.collection('clubs');

  // Get club data
  Future<Map<String, dynamic>?> getClubData(String clubID) async {
    try {
      DocumentSnapshot clubDoc = await clubsCollection.doc(clubID).get();

      if (clubDoc.exists) {
        Map<String, dynamic> clubData = clubDoc.data() as Map<String, dynamic>;
        return clubData;
      } else {
        print('Club not found for ID: $clubID');
      }
    } catch (e) {
      print('Error fetching club data: $e');
    }
    return null;
  }

  Future<String> getClubName(String clubID) async {
    try {
      DocumentSnapshot clubDoc = await clubsCollection.doc(clubID).get();
      if (clubDoc.exists) {
        Map<String, dynamic>? data = clubDoc.data() as Map<String, dynamic>?;
        return data?['clubName'] ?? "Unknown Club";
      } else {
        print('Club not found for ID: $clubID');
        return "Unknown Club";
      }
    } catch (e) {
      print('Error fetching club name: $e');
      return "Unknown Club";
    }
  }

  Future<void> createNewClubRequest({
    required String clubCreatorId,
    required String clubName,
    required String purpose,
    required String clubDescription,
    required String? clubImageUrl,
    required bool isPublic,
  }) async {
    try {
      final requestRef =
          FirebaseFirestore.instance.collection('clubCreationRequests').doc();
      final requestID = requestRef.id;

      final requestData = {
        'clubId': requestID,
        'clubCreatorId': clubCreatorId,
        'clubName': clubName,
        'clubPurpose': purpose,
        'clubDescription': clubDescription,
        'clubImageUrl': clubImageUrl ?? "",
        'isPublic': isPublic,
        'status': 'pending', // Initial status is pending
        'createdAt': FieldValue.serverTimestamp(),
      };

      await requestRef.set(requestData);
      print('Club creation request for "$clubName" submitted successfully!');
    } catch (e) {
      print('Error submitting club creation request: $e');
    }
  }

  Future<void> approveClubCreationRequest(String requestID) async {
    try {
      // Fetch the request data
      DocumentSnapshot requestDoc = await FirebaseFirestore.instance
          .collection('clubCreationRequests')
          .doc(requestID)
          .get();

      if (!requestDoc.exists) {
        print('Request not found.');
        return;
      }

      Map<String, dynamic> requestData =
          requestDoc.data() as Map<String, dynamic>;

      // Create the new club from the request data
      //final clubRef = FirebaseFirestore.instance.collection('clubs').doc();
      //final clubID = clubRef.id;
      createNewClub(
        clubId: requestID,
        clubName: requestData['clubName'],
        clubCreatorId: requestData['clubCreatorId'],
        clubDescription: requestData['clubDescription'],
        //createdAt: DateTime.now(),
        //memberCount: 0,
        clubImageUrl: requestData['clubImageUrl'],
        isPublic: requestData['isPublic'],
      );

      /*   // Add the new club to the clubs collection
      await clubRef.set(newClub.toFirestore());

      // Add the club creator as the first admin
      await addUserToClub(
        userID: requestData['clubCreatorId'],
        clubID: clubID,
        userName: await StudentUsersCollection()
            .getUsername(requestData['clubCreatorId']),
        role: 'admin',
      );
      ChatCollection().createClubChat(clubID, [requestData['clubCreatorId']]);*/
      // Update the status of the request to 'approved'
      await requestDoc.reference.update({'status': 'approved'});
      // delete the request
      //await requestDoc.reference.delete();
      print('Club creation request for "${requestData['clubName']}" approved!');
    } catch (e) {
      print('Error approving club creation request: $e');
    }
  }

  Future<void> rejectClubCreationRequest(String requestID) async {
    try {
      // Update the status of the request to 'rejected'
      await FirebaseFirestore.instance
          .collection('clubCreationRequests')
          .doc(requestID)
          .update({'status': 'rejected'});

      print('Club creation request rejected.');
    } catch (e) {
      throw ('Error rejecting club creation request: $e');
    }
  }

  /// Create a new club
  Future<void> createNewClub({
    required String clubId,
    required String clubCreatorId,
    required String clubName,
    required String clubDescription,
    required String? clubImageUrl,
    required bool isPublic,
  }) async {
    try {
      final clubRef = clubsCollection.doc(clubId);
      //final clubId = clubRef.id;

      final newClub = Club(
        clubID: clubId,
        clubName: clubName,
        clubCreatorId: clubCreatorId,
        clubDescription: clubDescription,
        createdAt: DateTime.now(),
        memberCount: 0,
        clubImageUrl: clubImageUrl ?? "",
        isPublic: isPublic,
      );

      await clubRef.set(newClub.toFirestore());
      await addUserToClub(
        userID: clubCreatorId,
        clubID: clubId,
        userName: await StudentUsersCollection().getUsername(clubCreatorId),
        role: 'admin',
      );
      await ChatCollection().createClubChat(clubId, [clubCreatorId]);
      print('Club "$clubName" created successfully!');
    } catch (e) {
      print('Error creating club: $e');
    }
  }

  Future<bool> checkMembership(String clubID, String userID) async {
    try {
      final snapshot = await clubsCollection
          .doc(clubID)
          .collection('clubMembers')
          .doc(userID)
          .get();
      // Return true if the document exists, otherwise false
      return snapshot.exists;
    } catch (e) {
      print('Error checking membership: $e');
      return false;
    }
  }

  /// Get the role of a user in a specific club
  Future<String?> getUserRoleInClub(String clubID, String userID) async {
    try {
      // Reference to the user's document in the clubMembers subcollection
      DocumentSnapshot memberDoc = await clubsCollection
          .doc(clubID)
          .collection('clubMembers')
          .doc(userID)
          .get();

      // Check if the document exists
      if (memberDoc.exists) {
        Map<String, dynamic> memberData =
            memberDoc.data() as Map<String, dynamic>;

        // Return the 'role' field from the document
        return memberData['role'] as String?;
      } else {
        print('User $userID is not a member of club $clubID.');
        return null;
      }
    } catch (e) {
      print('Error fetching user role in club $clubID: $e');
      return null;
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

  /// Add a user to the club with a specific role
  Future<void> addUserToClub({
    required String userID,
    required String clubID,
    required String userName,
    required String role,
  }) async {
    try {
      DocumentReference clubRef = clubsCollection.doc(clubID);
      DocumentReference memberRef =
          clubRef.collection('clubMembers').doc(userID);

      // Add the user to the club's members subcollection
      await memberRef.set({
        'userName': userName,
        'role': role,
        'joinedAt': FieldValue.serverTimestamp(),
      });

      // Increment the club's member count
      await clubRef.update({
        'memberCount': FieldValue.increment(1),
      });
      DocumentReference userRef =
          StudentUsersCollection().usersCollection.doc(userID);
      await userRef.update({
        'clubs':
            FieldValue.arrayUnion([clubID]) // Adds clubID to the 'clubs' array
      });
      // add member to group chat
      await ChatCollection().addMemberToChat(userID, clubID);

      print("User $userID added to club $clubID with role $role.");
    } catch (e) {
      print("Error adding user to club: $e");
    }
  }

  /// Remove a user from a club
  Future<bool> removeUserFromClub({
    required String userID,
    required String clubID,
  }) async {
    try {
      DocumentReference clubRef = clubsCollection.doc(clubID);
      DocumentReference memberRef =
          clubRef.collection('clubMembers').doc(userID);

      // Remove the user from the club's members subcollection
      await memberRef.delete();

      // Decrement the club's member count
      await clubRef.update({
        'memberCount': FieldValue.increment(-1),
      });
      //remove the club from user's joined clubs list
      DocumentReference userRef =
          StudentUsersCollection().usersCollection.doc(userID);
      await userRef.update({
        'clubs': FieldValue.arrayRemove([clubID])
      });
      // remove the user from club group chat
      await ChatCollection().removeMemberFromChat(userID, clubID);

      print("User $userID removed from club $clubID.");
      return true;
    } catch (e) {
      throw ("Error removing user from club: $e");
    }
  }

  /// Fetch all club members' ids
  Future<List<String>> fetchClubMembersIds(String clubID) async {
    try {
      QuerySnapshot membersSnapshot =
          await clubsCollection.doc(clubID).collection('clubMembers').get();
      List<String> members = membersSnapshot.docs.map((doc) {
        return doc.id;
      }).toList();
      print("Fetched ${members.length} members from club $clubID.");
      return members;
    } catch (e) {
      print("Error fetching members for club $clubID: $e");
      return [];
    }
  }

  /// Fetch all members of a club
  Future<List<ClubMember>> fetchClubMembers(String clubID) async {
    try {
      QuerySnapshot membersSnapshot =
          await clubsCollection.doc(clubID).collection('clubMembers').get();

      List<ClubMember> members = membersSnapshot.docs.map((doc) {
        return ClubMember.fromFirestore(
            doc.data() as Map<String, dynamic>, doc.id);
      }).toList();

      print("Fetched ${members.length} members from club $clubID.");
      return members;
    } catch (e) {
      print("Error fetching members for club $clubID: $e");
      return [];
    }
  }

  /// Delete a club
  Future<void> deleteClub(String clubID) async {
    try {
      // Delete all members of the club
      /*CollectionReference membersRef =
          clubsCollection.doc(clubID).collection('clubMembers');
      QuerySnapshot membersSnapshot = await membersRef.get();
      for (var member in membersSnapshot.docs) {
        await member.reference.delete();
      }
*/
      // Delete the club document
      await clubsCollection.doc(clubID).delete();
      //delete club group chat
      await ChatCollection().deleteChat(clubID);
      print('Club with ID $clubID deleted successfully.');
    } catch (e) {
      print('Error deleting club: $e');
    }
  }

//change to get clubs from users collection field 'clubs' array (may make it in user.dart)
  Stream<List<Club>> getAllClubs(String userId) {
    return Rx.combineLatest2(
      getAdminClubs(userId),
      getMemberClubs(userId),
      (List<Club> adminClubs, List<Club> memberClubs) {
        return {...adminClubs, ...memberClubs}
            .toList(); // Merge without duplicates
      },
    );
  }

  Stream<List<Club>> getAdminClubs(String userId) {
    return FirebaseFirestore.instance
        .collection('clubs')
        .snapshots()
        .asyncMap((snapshot) async {
      final clubs = <Club>[];
      for (var doc in snapshot.docs) {
        final members = await doc.reference.collection('clubMembers').get();
        final isMember = members.docs.any((member) {
          final data = member.data();
          return data['role'] == 'admin' && member.id == userId;
        });
        if (isMember) {
          clubs.add(Club.fromFirestore(doc.data(), doc.id));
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
          return data['role'] == 'member' && member.id == userId;
        });
        if (isMember) {
          clubs.add(Club.fromFirestore(doc.data(), doc.id));
        }
      }
      return clubs;
    });
  }

  /// Search clubs by name
  Future<List<Club>> searchClubsByName(String searchTerm) async {
    try {
      QuerySnapshot snapshot = await clubsCollection
          .where('clubName', isGreaterThanOrEqualTo: searchTerm)
          .where('clubName', isLessThanOrEqualTo: searchTerm + '\uf8ff')
          .get();

      List<Club> clubs = snapshot.docs.map((doc) {
        return Club.fromFirestore(doc.data() as Map<String, dynamic>, doc.id);
      }).toList();

      print('Found ${clubs.length} clubs matching $searchTerm');
      return clubs;
    } catch (e) {
      print('Error searching for clubs: $e');
      return [];
    }
  }

  Future<List<Map<String, dynamic>>> getAnnouncements(String clubID) async {
    try {
      final docSnapshot = await clubsCollection
          .doc(clubID)
          .collection('announcements')
          .orderBy('timestamp', descending: true)
          .get();
      if (docSnapshot.docs.isNotEmpty) {
        final data = docSnapshot.docs.map((doc) {
          return Announcement(
                  clubId: clubID, // not needed i think but still
                  title: doc.id,
                  content: doc['content'],
                  duration: doc['duration'],
                  timestamp: (doc['timestamp'] as Timestamp).toDate())
              .toMap();
        });
        return List<Map<String, dynamic>>.from(data);
      } else {
        return [];
      }
    } catch (e) {
      print('Failed to fetch announcements: $e');
      throw Exception('Failed to fetch announcements: $e');
    }
  }
}

class ClubMember {
  final String userID;
  final String userName;
  final String role;
  final DateTime joinedAt;

  ClubMember({
    required this.userID,
    required this.userName,
    required this.role,
    required this.joinedAt,
  });

  factory ClubMember.fromFirestore(Map<String, dynamic> data, String userID) {
    return ClubMember(
      userID: userID,
      userName: data['userName'] ?? 'Unknown User',
      role: data['role'] ?? 'member',
      joinedAt: (data['joinedAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
    );
  }
}
