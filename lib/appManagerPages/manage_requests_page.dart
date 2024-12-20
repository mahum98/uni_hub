import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:uni_hub/components/club.dart';

class ManageRequestsPage extends StatefulWidget {
  @override
  State<ManageRequestsPage> createState() {
    return ManageRequestsPageState();
  }
}

Stream<List<Map<String, dynamic>>> getPendingClubCreationRequests() {
  return FirebaseFirestore.instance
      .collection('clubCreationRequests')
      .where('status', isEqualTo: 'pending')
      .snapshots()
      .map((snapshot) {
    return snapshot.docs.map((doc) {
      Map<String, dynamic> data = doc.data() as Map<String, dynamic>;
      data['id'] = doc.id; // Add document ID for reference
      return data;
    }).toList();
  });
}

class ManageRequestsPageState extends State<ManageRequestsPage> {
  Future<void> approveRequest(String requestID) async {
    try {
      final clubsCollection = ClubsCollection();
      await clubsCollection.approveClubCreationRequest(requestID);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("Request approved successfully.")),
      );
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("Error approving request: $e")),
      );
    }
  }

  Future<void> rejectRequest(String requestID) async {
    try {
      final clubsCollection = ClubsCollection();
      await clubsCollection.rejectClubCreationRequest(requestID);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("Request rejected successfully.")),
      );
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("Error rejecting request: $e")),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('Manage Club Requests'),
      ),
      body: StreamBuilder<List<Map<String, dynamic>>>(
        stream: getPendingClubCreationRequests(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return Center(child: CircularProgressIndicator());
          }

          if (snapshot.hasError) {
            return Center(child: Text("Error: ${snapshot.error}"));
          }

          if (!snapshot.hasData || snapshot.data!.isEmpty) {
            return Center(child: Text("No pending requests."));
          }

          final requests = snapshot.data!;

          return ListView.builder(
            itemCount: requests.length,
            itemBuilder: (context, index) {
              final request = requests[index];
              return Card(
                margin: EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                child: ListTile(
                  title: Text(request['clubName']),
                  subtitle: Text("Requested by: ${request['clubCreatorId']}"),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        icon: Icon(Icons.check, color: Colors.green),
                        onPressed: () => approveRequest(request['id']),
                      ),
                      IconButton(
                        icon: Icon(Icons.close, color: Colors.red),
                        onPressed: () => rejectRequest(request['id']),
                      ),
                    ],
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }
}
