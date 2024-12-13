import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

class ManageUsersPage extends StatefulWidget {
  @override
  State<ManageUsersPage> createState() {
    return ManageUsersPageState();
  }
}

class ManageUsersPageState extends State<ManageUsersPage> {
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('Semester Calendar'),
      ),
    );
  }
}
