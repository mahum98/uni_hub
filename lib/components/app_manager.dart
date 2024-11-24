import 'package:cloud_firestore/cloud_firestore.dart';

class AppManager {
  final String managerID;
  final String managerName;
  final String managerEmail;
  //final String userRole;

  AppManager({
    required this.managerID,
    required this.managerName,
    required this.managerEmail,
   // this.userRole = 'appManager',
  });

  // Factory method to create a manager instance from Firestore document
  factory AppManager.fromFirestore(Map<String, dynamic> data) {
    return AppManager(
      managerID: data['managerID'] ?? '',
      managerName: data['managerName'] ?? '',
      managerEmail: data['managerEmail'] ?? '',
    );
  }

  // Method to convert manager instance to Firestore data format
  Map<String, dynamic> toFirestore() {
    return {
      'managerID': managerID,
      'managerName': managerName,
      'managerEmail': managerEmail,
    };
  }
}
class ManagersCollection {
  final CollectionReference managersCollection =
  FirebaseFirestore.instance.collection('appManagers');


  // Checks if the email exists in managerCollection
  Future<bool> isEmailInManagersCollection({required String email}) async {
    QuerySnapshot querySnapshot =
    await managersCollection.where("managerEmail", isEqualTo: email).get();
    return querySnapshot.docs.isNotEmpty;
  }

  // Checks if the name exists in usersCollection
  Future<bool> isNameInManagersCollection({required String name}) async {
    QuerySnapshot querySnapshot =
    await managersCollection.where("ManagerName", isEqualTo: name).get();
    return querySnapshot.docs.isNotEmpty;
  }


  // Future<void> updateInterests({
  //   required String userId,
  //   required List interests,
  // }) async {
  //   try {
  //     await usersCollection.doc(userId).update({
  //       "interests": interests,
  //     });
  //   } catch (e) {
  //     print("Error updating interests: $e");
  //   }
  // }

  //add user to db
  Future<void> addUserInfo({
    required String managerID,
    required String managerEmail,
    required String managerName,

  }) async {
    try {
      await managersCollection.doc(managerID).set({
        "managerEmail": managerEmail,
        "managerName": managerName,
      });
    } catch (e) {
      print("Error adding user info: $e");
    }
  }
}
