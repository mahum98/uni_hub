import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import '../../themes/custom_scaffold.dart';

class TasksPage extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return CustomScaffold(
      appBar: AppBar(
        title: const Text('My Tasks'),
      ),
      body: Center(
        child: Text("Tasks"),
      ),
    );
  }
}
