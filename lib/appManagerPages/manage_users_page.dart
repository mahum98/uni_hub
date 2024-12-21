import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:fluttertoast/fluttertoast.dart';
import 'package:uni_hub/appManagerPages/user_view_page.dart';
import 'package:uni_hub/components/user.dart';

class ManageUsersPage extends StatefulWidget {
  @override
  State<ManageUsersPage> createState() {
    return ManageUsersPageState();
  }
}

class ManageUsersPageState extends State<ManageUsersPage> {
  final StudentUsersCollection _usersCollection = StudentUsersCollection();
  List<StudentUser> _users = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _fetchUsers();
  }

  // Fetch all users from Firestore
  Future<void> _fetchUsers() async {
    try {
      List<StudentUser> users = await _usersCollection.getAllUsers();
      setState(() {
        _users = users;
        _isLoading = false;
      });
    } catch (e) {
      print("Error fetching users: $e");
      setState(() {
        _isLoading = false;
      });
    }
  }

  // Delete a user
  Future<void> _deleteUser(String userID) async {
    try {
      await _usersCollection.deleteUser(userID);
      setState(() {
        _users.removeWhere((user) => user.userID == userID);
      });
      Fluttertoast.showToast(msg: "User deleted successfully!");
    } catch (e) {
      print("Error deleting user: $e");
      Fluttertoast.showToast(msg: "Failed to delete user.");
    }
  }

  // View user details
  Future<void> _viewUser(String userID) async {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => UserViewPage(userId: userID),
      ),
    );
  }

  // Suspend a user (update role to suspended)
  Future<void> _suspendUser(String userID) async {
    // try {
    //   await _usersCollection.suspendUser(userID); // Replace with your suspension logic.
    //   ScaffoldMessenger.of(context).showSnackBar(
    //     SnackBar(content: Text("User suspended successfully!")),
    //   );
    // } catch (e) {
    //   print("Error suspending user: $e");
    //   ScaffoldMessenger.of(context).showSnackBar(
    //     SnackBar(content: Text("Failed to suspend user.")),
    //   );
    // }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('Manage Users'),
      ),
      body: _isLoading
          ? Center(child: CircularProgressIndicator())
          : ListView.builder(
              itemCount: _users.length,
              itemBuilder: (context, index) {
                final user = _users[index];
                return ListTile(
                  leading: CircleAvatar(
                    backgroundImage: NetworkImage(user.profilePicture),
                    onBackgroundImageError: (_, __) => const Icon(Icons.person),
                  ),
                  title: Text(user.username),
                  subtitle: Text(user.email),
                  trailing: PopupMenuButton<String>(
                    onSelected: (value) async {
                      if (value == 'view') {
                        await _viewUser(user.userID);
                      } else if (value == 'delete') {
                        await _deleteUser(user.userID);
                      } else if (value == 'suspend') {
                        await _suspendUser(user.userID);
                      }
                    },
                    itemBuilder: (context) => [
                      PopupMenuItem(
                        value: 'view',
                        child: Text('View Details'),
                      ),
                      PopupMenuItem(
                        value: 'delete',
                        child: Text('Delete'),
                      ),
                      PopupMenuItem(
                        value: 'suspend',
                        child: Text('Suspend'),
                      ),
                    ],
                  ),
                );
              },
            ),
    );
  }
}
