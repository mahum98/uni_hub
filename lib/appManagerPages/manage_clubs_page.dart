import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

class ManageClubsPage extends StatefulWidget {
  @override
  State<ManageClubsPage> createState() {
    return ManageClubsPageState();
  }
}

class ManageClubsPageState extends State<ManageClubsPage> {
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('Semester Calendar'),
      ),
    );
  }
}
