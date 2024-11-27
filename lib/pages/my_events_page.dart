import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import '../themes/custom_scaffold.dart';

class MyEventsPage extends StatelessWidget {


  @override
  Widget build(BuildContext context) {
    return CustomScaffold(
      appBar: AppBar(
        title: const Text('My Events'),),
      body: Center(
        child: Text("Events"),
      ),
    );
  }
}