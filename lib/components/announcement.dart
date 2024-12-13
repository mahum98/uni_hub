import 'package:cloud_firestore/cloud_firestore.dart';

class Announcement {
  final String clubId;
  final String title;
  final String content;
  final int duration;
  final DateTime timestamp;

  Announcement({
    required this.clubId,
    required this.title,
    required this.content,
    required this.duration,
    required this.timestamp,
  });

  Map<String, dynamic> toMap() {
    return {
      'title': title,
      'content': content,
      'timestamp': Timestamp.fromDate(timestamp),
      'duration': duration,
    };
  }
}
