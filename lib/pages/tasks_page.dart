import 'package:flutter/cupertino.dart';

import '../themes/custom_scaffold.dart';

class TasksPage extends StatelessWidget {


  @override
  Widget build(BuildContext context) {
    return CustomScaffold(
      body: Center(
        child: Text("Tasks"),
      ),
    );
  }
}