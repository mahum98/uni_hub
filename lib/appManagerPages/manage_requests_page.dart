import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

class ManageRequestsPage extends StatefulWidget {
  @override
  State<ManageRequestsPage> createState() {
    return ManageRequestsPageState();
  }
}

class ManageRequestsPageState extends State<ManageRequestsPage> {
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('Requests Page'),
      ),
    );
  }
}


