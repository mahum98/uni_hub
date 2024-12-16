import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:fluttertoast/fluttertoast.dart';
import 'package:uni_hub/components/event.dart';

class ResponsePage extends StatelessWidget {
  final Event event;
  final String userID;
  final String userName;
  final Map<String, dynamic> answers;

  const ResponsePage({
    required this.event,
    required this.userID,
    required this.userName,
    required this.answers,
    Key? key,
  }) : super(key: key);

  // Method to approve registration request
  Future<void> _approveRequest() async {
    try {
      // Register user to the event
      await FirebaseFirestore.instance
          .collection('events')
          .doc(event.eventID)
          .collection('registeredUsers')
          .doc(userID)
          .set({
        'userName': userName,
        'registeredAt': FieldValue.serverTimestamp(),
      });

      // Update the request status to 'approved'
      await FirebaseFirestore.instance
          .collection('events')
          .doc(event.eventID)
          .collection('registrationRequests')
          .doc(userID)
          .update({
        'status': 'approved',
      });
      Fluttertoast.showToast(
          msg: 'User approved and registered successfully!',
          toastLength: Toast.LENGTH_SHORT);
    } catch (e) {
      Fluttertoast.showToast(
          msg: 'failed to approve', toastLength: Toast.LENGTH_SHORT);
    }
  }

  // Method to reject registration request
  Future<void> _rejectRequest() async {
    try {
      // Update the request status to 'rejected'
      await FirebaseFirestore.instance
          .collection('events')
          .doc(event.eventID)
          .collection('registrationRequests')
          .doc(userID)
          .update({
        'status': 'rejected',
      });

      print("User rejected successfully!");
    } catch (e) {
      print("Failed to reject user: $e");
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text("Registration Request for $userName"),
      ),
      body: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text("User Name: $userName",
                style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 10),
            Text("Answers:", style: Theme.of(context).textTheme.titleMedium),
            ...answers.entries.map((entry) {
              return Padding(
                padding: const EdgeInsets.symmetric(vertical: 5.0),
                child: Text("${entry.key}: ${entry.value}"),
              );
            }).toList(),
            const SizedBox(height: 20),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                ElevatedButton(
                  onPressed: _approveRequest,
                  child: const Text("Approve"),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.green, // Green color for approve
                  ),
                ),
                ElevatedButton(
                  onPressed: _rejectRequest,
                  child: const Text("Reject"),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.red, // Red color for reject
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
