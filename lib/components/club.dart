import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:rxdart/rxdart.dart';
import 'package:uni_hub/components/announcement.dart';
import 'package:uni_hub/components/chat.dart';
import 'package:uni_hub/components/user.dart';

class Club {
  final String clubID;
  final String clubName;
  final String clubCreatorId;
  final String clubDescription;
  final DateTime createdAt;
  final int memberCount;
  final String clubImageUrl;
  final bool isPublic;
  final String status;
  final String? rejectionReason;

  Club(
      {required this.clubID,
      required this.clubName,
      required this.clubCreatorId,
      required this.clubDescription,
      required this.createdAt,
      required this.memberCount,
      required this.clubImageUrl,
      required this.isPublic,
      required this.status,
      this.rejectionReason});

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
        status: data['status'] ?? 'pending',
        rejectionReason: data['rejectionReason'] as String?);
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
      'isPublic': isPublic,
      'status': status,
      'rejectionReason': rejectionReason
    };
  }

  Future<bool> updateStatus(String newStatus) async {
    try {
      // if (newStatus == this.status) return false;
      await ClubsCollection()
          .clubsCollection
          .doc(this.clubID)
          .update({'status': newStatus});
      return true;
    } catch (e) {
      print('error updating club status: $e');
      return false;
    }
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
      await createNewClub(
          clubId: requestID,
          clubCreatorId: clubCreatorId,
          clubName: clubName,
          clubDescription: clubDescription,
          clubImageUrl: clubImageUrl,
          isPublic: isPublic);
      await requestRef.set(requestData);
      print('Club creation request for "$clubName" submitted successfully!');
    } catch (e) {
      print('Error submitting club creation request: $e');
    }
  }

  Future<void> approveClubCreationRequest(String clubId) async {
    try {
      await clubsCollection.doc(clubId).update({'status': 'active'});
      await FirebaseFirestore.instance
          .collection('clubCreationRequests')
          .doc(clubId)
          .delete();
      print('Club creation request approved!');
    } catch (e) {
      print('Error approving club creation request: $e');
    }
  }

  Future<void> rejectClubCreationRequest(String clubId) async {
    try {
      /*// Update the status of the club to 'rejected'
      await clubsCollection.doc(clubId).update({'status': 'disabled'});
      await FirebaseFirestore.instance
          .collection('clubCreationRequests')
          .doc(clubId)
          .delete();*/
      await deleteClub(clubId);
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
          clubID: clubRef.id,
          clubName: clubName,
          clubCreatorId: clubCreatorId,
          clubDescription: clubDescription,
          createdAt: DateTime.now(),
          memberCount: 0,
          clubImageUrl: clubImageUrl ?? "",
          isPublic: isPublic,
          status: 'pending');

      await clubRef.set(newClub.toFirestore());
      await addUserToClub(
        userID: clubCreatorId,
        clubID: clubId,
        userName: await StudentUsersCollection().getUsername(clubCreatorId),
        role: 'admin',
      );
      await ChatCollection().createClubChat(clubId);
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

  /// Helper method to fix the 'club' array in user documents
  Future<void> addClubsToUsersArray() async {
    final users = await FirebaseFirestore.instance.collection('users').get();
    for (var user in users.docs) {
      final clubsSnapshot =
          await getAllClubs(user.id).first; // get first event from stream
      final clubIds = clubsSnapshot.map((c) => c.clubID).toList();
      await user.reference.set({'clubs': clubIds, 'club': FieldValue.delete()},
          SetOptions(merge: true)); // merge to avoid overwriting
    }
  }

  /// helper method to fix 'memberCount' field in club documents
  Future<void> updateAllClubMemberCounts() async {
    final FirebaseFirestore firestore = FirebaseFirestore.instance;
    final clubsCollection = firestore.collection('clubs');

    try {
      final clubSnapshots = await clubsCollection.get();

      for (final clubDoc in clubSnapshots.docs) {
        final clubId = clubDoc.id;
        final membersSnapshot =
            await clubsCollection.doc(clubId).collection('clubMembers').get();

        final memberCount = membersSnapshot.size;

        await clubsCollection.doc(clubId).update({
          'memberCount': memberCount,
        });

        print('Updated $clubId with memberCount: $memberCount');
      }

      print('All clubs updated successfully.');
    } catch (e) {
      print('Error updating member counts: $e');
    }
  }

  /// helper method
  /// Automatically assigns a predefined list of users to clubs that match their interests,
  /// skipping any clubs the user is already a member of.
  Future<void> autoAssignUsersToClubs() async {
    final firestore = FirebaseFirestore.instance;
    final clubsCol = firestore.collection('clubs');
    final usersCol = firestore.collection('users');

    // List of all user IDs to auto assign
    final userIds = [
      /*add uids here*/
    ];

    for (final uid in userIds) {
      final userSnap = await usersCol.doc(uid).get();
      if (!userSnap.exists) {
        print('User $uid not found, skipping.');
        continue;
      }

      final userData = userSnap.data()!;
      final interests = (userData['interests'] as List<dynamic>?)
              ?.map((i) => (i as String).toLowerCase())
              .toList() ??
          [];
      final userName = userData['username'] as String? ?? 'Unknown';

      if (interests.isEmpty) {
        print('User $uid has no interests, skipping.');
        continue;
      }

      final clubSnapshots = await clubsCol.get();
      for (final clubDoc in clubSnapshots.docs) {
        final clubId = clubDoc.id;
        final clubData = clubDoc.data();
        final clubName = (clubData['clubNameLower'] ?? '') as String;

        final matches =
            interests.any((interest) => clubName.contains(interest));
        if (!matches) continue;

        final memberDoc =
            await clubsCol.doc(clubId).collection('clubMembers').doc(uid).get();

        if (memberDoc.exists) {
          print('User $uid already in club $clubId, skipping.');
          continue;
        }

        await addUserToClub(
          userID: uid,
          clubID: clubId,
          userName: userName,
          role: 'member',
        );

        print('Added user $uid to club $clubId.');
      }
    }

    print('autoAssignUsersToClubs completed.');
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
            FieldValue.arrayUnion([clubID]) // Add clubID to the 'clubs' array
      });
      // add member to group chat
      await ChatCollection().addMemberToChat(userID, clubID);
      FirebaseMessaging.instance.subscribeToTopic(clubID);
      //  await FCMService().subscribeToTopic([userID], clubID);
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
      FirebaseMessaging.instance.unsubscribeFromTopic(clubID);
      //  await FCMService().unsubscribeFromTopic([userID], clubID);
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

  Stream<List<Club>> getAdminClubs(String userId,
      {int limit = 10, String? startAfterClubId}) {
    return FirebaseFirestore.instance
        .collection('users')
        .doc(userId)
        .snapshots()
        .asyncMap((userDoc) async {
      if (!userDoc.exists) return [];
      final clubIds = List<String>.from(userDoc.data()?['clubs'] ?? []);
      if (clubIds.isEmpty) return [];

      // Apply pagination using clubId
      int startIndex = 0;
      if (startAfterClubId != null) {
        startIndex = clubIds.indexOf(startAfterClubId) + 1;
        if (startIndex >= clubIds.length) return [];
      }
      final paginatedClubIds = clubIds.sublist(
          startIndex,
          startIndex + limit > clubIds.length
              ? clubIds.length
              : startIndex + limit);

      final List<Club> adminClubs = [];
      for (int i = 0; i < paginatedClubIds.length; i += 10) {
        final batchIds = paginatedClubIds.sublist(
            i,
            i + 10 > paginatedClubIds.length
                ? paginatedClubIds.length
                : i + 10);
        final batchSnapshot = await clubsCollection
            .where(FieldPath.documentId, whereIn: batchIds)
            .get();

        for (var doc in batchSnapshot.docs) {
          final memberDoc =
              await doc.reference.collection('clubMembers').doc(userId).get();
          if (memberDoc.exists && memberDoc.data()?['role'] == 'admin') {
            adminClubs.add(
                Club.fromFirestore(doc.data() as Map<String, dynamic>, doc.id));
          }
        }
      }
      return adminClubs;
    });
  }

  Stream<List<Club>> getMemberClubs(String userId,
      {int limit = 10, String? startAfterClubId}) {
    return FirebaseFirestore.instance
        .collection('users')
        .doc(userId)
        .snapshots()
        .asyncMap((userDoc) async {
      if (!userDoc.exists) return [];
      final clubIds = List<String>.from(userDoc.data()?['clubs'] ?? []);
      if (clubIds.isEmpty) return [];

      // Apply pagination using clubId
      int startIndex = 0;
      if (startAfterClubId != null) {
        startIndex = clubIds.indexOf(startAfterClubId) + 1;
        if (startIndex >= clubIds.length) return [];
      }
      final paginatedClubIds = clubIds.sublist(
          startIndex,
          startIndex + limit > clubIds.length
              ? clubIds.length
              : startIndex + limit);

      final List<Club> memberClubs = [];
      for (int i = 0; i < paginatedClubIds.length; i += 10) {
        final batchIds = paginatedClubIds.sublist(
            i,
            i + 10 > paginatedClubIds.length
                ? paginatedClubIds.length
                : i + 10);
        final batchSnapshot = await clubsCollection
            .where(FieldPath.documentId, whereIn: batchIds)
            .get();

        for (var doc in batchSnapshot.docs) {
          final memberDoc =
              await doc.reference.collection('clubMembers').doc(userId).get();
          if (memberDoc.exists && memberDoc.data()?['role'] == 'member') {
            memberClubs.add(
                Club.fromFirestore(doc.data() as Map<String, dynamic>, doc.id));
          }
        }
      }
      return memberClubs;
    });
  }

  Future<List<Club>> getRequestedClubs(String userId) async {
    final requests = await FirebaseFirestore.instance
        .collection('joinRequests')
        .where('userId', isEqualTo: userId)
        .get();

    // Collect the futures for the club data retrieval
    final futures = requests.docs.map((request) async {
      final d = request.data();
      final clubs = await ClubsCollection().getClubData(d['clubId']);
      if (clubs != null) {
        return Club.fromFirestore(clubs, d['clubId']);
      }
      return null; // Explicitly return null for non-existing clubs
    }).toList();

    // Wait for all futures to resolve and filter out any null values
    final result = await Future.wait(futures);
    return result.whereType<Club>().toList(); // Remove any nulls from the list
  }

  /// Search clubs by name
  /* Future<List<Club>> searchClubsByName(String searchTerm) async {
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
  }*/
  Future<List<Club>> searchClubsByName(String query) async {
    if (query.isEmpty) return [];

    try {
      // Query using clubNameLower (case-insensitive)
      final querySnapshot = await clubsCollection
          .where('clubNameLower', isGreaterThanOrEqualTo: query)
          .where('clubNameLower', isLessThanOrEqualTo: '$query\uf8ff')
          .where('status', isNotEqualTo: 'pending')
          .limit(20) // Limit results to improve performance
          .get();

      List<Club> clubs = querySnapshot.docs.map((doc) {
        return Club.fromFirestore(doc.data() as Map<String, dynamic>, doc.id);
      }).toList();

      // Fallback: If no results and clubNameLower might not exist, query clubName
      if (clubs.isEmpty) {
        final fallbackSnapshot = await clubsCollection
            .where('clubName', isGreaterThanOrEqualTo: query)
            .where('clubName', isLessThanOrEqualTo: '$query\uf8ff')
            .limit(20)
            .get();

        clubs = fallbackSnapshot.docs.map((doc) {
          return Club.fromFirestore(doc.data() as Map<String, dynamic>, doc.id);
        }).toList();
      }

      return clubs;
    } catch (e) {
      print('Error searching clubs: $e');
      return [];
    }
  }

  Future<void> _deleteExpiredAnnouncements(String clubId) async {
    try {
      final now = DateTime.now();

      // Fetch announcements
      final query =
          await clubsCollection.doc(clubId).collection('announcements').get();

      final batch = FirebaseFirestore.instance.batch();

      for (var doc in query.docs) {
        final data = doc.data();
        final creationTimestamp = (data['timestamp'] as Timestamp).toDate();
        final duration = data['duration'] ?? 1;

        // Calculate the expiration date
        final expirationDate = creationTimestamp.add(Duration(days: duration));

        if (now.isAfter(expirationDate)) {
          // Add to batch delete if expired
          batch.delete(doc.reference);
        }
      }

      // Commit batch delete
      await batch.commit();
      print('Expired announcements deleted successfully.');
    } catch (e) {
      print('Error deleting expired announcements: $e');
    }
  }

  Future<List<Map<String, dynamic>>> getAnnouncements(String clubID) async {
    try {
      await _deleteExpiredAnnouncements(clubID);
      final query = await clubsCollection
          .doc(clubID)
          .collection('announcements')
          .orderBy('timestamp', descending: true)
          .get();

      if (query.docs.isNotEmpty) {
        final data = query.docs.map((doc) {
          return Announcement(
                  clubId: clubID,
                  // not needed i think but still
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
