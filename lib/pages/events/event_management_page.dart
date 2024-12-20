import 'package:flutter/cupertino.dart';

class EventManagementPage extends StatefulWidget {
  final String clubID;
  const EventManagementPage({Key? key, required this.clubID}) : super(key: key);

  @override
  State<EventManagementPage> createState() {
    return EventManagementPageState();
  }
}

class EventManagementPageState extends State<EventManagementPage> {
  List<String> announcements = ["Welcome to the club!", "Next meeting: Friday"];

  @override
  Widget build(BuildContext context) {
    // TODO: implement build
    throw UnimplementedError();
  }
}
