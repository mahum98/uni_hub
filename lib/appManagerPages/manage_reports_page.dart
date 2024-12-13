import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

class ManageReportsPage extends StatefulWidget {
  @override
  State<ManageReportsPage> createState() {
    return ManageReportsPageState();
  }
}

class ManageReportsPageState extends State<ManageReportsPage> {
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('Semester Calendar'),
      ),
    );
  }
}
