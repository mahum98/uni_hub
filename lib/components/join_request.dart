import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:uni_hub/components/club.dart';
import 'package:uni_hub/components/notification_model.dart';
import 'package:uni_hub/components/user.dart';

class JoinRequest {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final String collectionName = 'joinRequests';

  Future<List<StudentUser>> getPendingRequests(String clubId) async {
    try {
      final snapshot = await _firestore
          .collection(collectionName)
          .where('clubId', isEqualTo: clubId)
          .where('status', isEqualTo: 'pending')
          .get();

      final users = await Future.wait(snapshot.docs.map((doc) async {
        final id = doc.data()['userId'] as String;
        final userDoc =
            await StudentUsersCollection().usersCollection.doc(id).get();
        return StudentUser.fromFirestore(
            userDoc.data() as Map<String, dynamic>, id);
      }));

      return users;
    } catch (e) {
      throw Exception('Failed to fetch join requests: $e');
    }
  }

  Future<List<Map<String, dynamic>>> getPendingJRequests(String clubID) async {
    try {
      final snapshot = await _firestore
          .collection(collectionName)
          .where('clubID', isEqualTo: clubID)
          .where('status', isEqualTo: 'pending')
          .get();

      return snapshot.docs.map((doc) => doc.data()).toList();
    } catch (e) {
      throw Exception('Failed to fetch join requests: $e');
    }
  }

  Future<bool> approveRequest(String clubID, String userID) async {
    try {
      final querySnapshot = await _firestore
          .collection(collectionName)
          .where('clubId', isEqualTo: clubID)
          .where('userId', isEqualTo: userID)
          .get();

      for (final doc in querySnapshot.docs) {
        await doc.reference.delete();
        // await doc.reference.update({'status': 'approved'});
      }
      String userName = await StudentUsersCollection().getUsername(userID);
      await ClubsCollection().addUserToClub(
          userID: userID, clubID: clubID, userName: userName, role: 'member');
      return true;
    } catch (e) {
      throw Exception('Failed to approve request: $e');
    }
  }

  Future<bool> denyRequest(String clubID, String userID) async {
    try {
      final querySnapshot = await _firestore
          .collection(collectionName)
          .where('clubId', isEqualTo: clubID)
          .where('userId', isEqualTo: userID)
          .get();
      for (final doc in querySnapshot.docs) {
        //  await doc.reference.update({'status': 'denied'});
        await doc.reference.delete();
      }

      return true;
    } catch (e) {
      throw Exception('Failed to deny request: $e');
    }
  }

  Future<bool> undoRequest(String clubID, String userID) async {
    try {
      final docRef = await _firestore
          .collection(collectionName)
          .where('clubId', isEqualTo: clubID)
          .where('userId', isEqualTo: userID)
          .get();
      _firestore.collection(collectionName).doc(docRef.docs.first.id).delete();

      final notRefs = await _firestore
          .collection('notifications')
          .where('type', isEqualTo: 'join_request')
          .where('clubId', isEqualTo: clubID)
          .where('senderId', isEqualTo: userID)
          .get();
      for (final doc in notRefs.docs) {
        await doc.reference.delete();
      }
      return true;
    } catch (e) {
      throw Exception('Failed to undo request $e');
    }
  }

  Future<bool> createJoinRequest(String clubID, String userID) async {
    try {
      await _firestore.collection(collectionName).add({
        'clubId': clubID,
        'userId': userID,
        'status': 'pending',
        'timestamp': FieldValue.serverTimestamp(),
      });
      return true;
    } catch (e) {
      throw Exception('Failed to create join request: $e');
    }
  }
}
