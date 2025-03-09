import 'package:flutter/material.dart';
import 'package:uni_hub/components/event.dart';

class ResponsePage extends StatelessWidget {
  final Event event;
  final String userId;
  final String userName;
  final Map<String, dynamic> answers;

  const ResponsePage({
    required this.event,
    required this.userId,
    required this.userName,
    required this.answers,
    Key? key,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text("Responses for $userName")),
      body: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: answers.entries.map((entry) {
            return Padding(
              padding: const EdgeInsets.symmetric(vertical: 8.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    entry.key,
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                  SizedBox(height: 4),
                  Text(entry.value.toString()),
                ],
              ),
            );
          }).toList(),
        ),
      ),
    );
  }
}