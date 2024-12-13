import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

class ManageCalendarPage extends StatefulWidget {
  @override
  State<ManageCalendarPage> createState() {
    return ManageCalendarPageState();
  }
}

class ManageCalendarPageState extends State<ManageCalendarPage> {
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('Semester Calendar'),
      ),
    );
  }
}
