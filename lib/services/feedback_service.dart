import 'dart:convert';
import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';

class FeedbackService {
  static const String apiUrl = 'http://192.168.100.240:5000';
  //  'https://event-prediction-unihub-fb067f672467.herokuapp.com';

  // Trigger event report generation
  Future<void> generateEventReport(String eventId) async {
    try {
      final response = await http.post(
        Uri.parse('$apiUrl/generate-event-report'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({'eventID': eventId}),
      );

      if (response.statusCode != 200) {
        final errorBody = json.decode(response.body);
        throw Exception(
            'Failed to generate report: ${errorBody['error'] ?? response.body}');
      }

      final result = jsonDecode(response.body) as Map<String, dynamic>;
      final report = result['report'] as Map<String, dynamic>;
      final flaggedComments =
          List<String>.from(report['flagged_comments'] ?? []);

      if (flaggedComments.isNotEmpty) {
        final batch = FirebaseFirestore.instance.batch();
        for (var feedbackId in flaggedComments) {
          final feedbackRef = FirebaseFirestore.instance
              .collection('events')
              .doc(eventId)
              .collection('feedback')
              .doc(feedbackId);
          batch.update(feedbackRef, {'isFlagged': true});

          final reportRef =
              FirebaseFirestore.instance.collection('reports').doc();
          batch.set(reportRef, {
            'reporterID': 'system',
            'targetID': feedbackId,
            'targetType': 'feedback',
            'eventID': eventId,
            'description': 'Auto-flagged due to inappropriate content',
            'timestamp': FieldValue.serverTimestamp(),
          });
        }
        await batch.commit();
      }
    } catch (e) {
      debugPrint('Failed to generate report for event $eventId: $e');
      rethrow;
    }
  }

  // Performance report
  Future<Map<String, dynamic>> getEventPerformanceReport(String eventId) async {
    try {
      final response = await http.post(
        Uri.parse('$apiUrl/generate-event-report'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({'eventID': eventId}),
      );

      if (response.statusCode != 200) {
        throw Exception('Failed to fetch report: ${response.body}');
      }

      final result = jsonDecode(response.body) as Map<String, dynamic>;
      return result['report'] as Map<String, dynamic>;
    } catch (e) {
      debugPrint('Failed to fetch performance report: $e');
      rethrow;
    }
  }

  // Club Health Dashboard
  Future<Map<String, dynamic>> getClubHealthReport(String clubId) async {
    try {
      final response = await http.post(
        Uri.parse('$apiUrl/generate-club-health'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({'clubID': clubId}),
      );

      if (response.statusCode != 200) {
        throw Exception('Failed to fetch club health: ${response.body}');
      }

      final result = jsonDecode(response.body) as Map<String, dynamic>;
      return result['report'] as Map<String, dynamic>;
    } catch (e) {
      debugPrint('Failed to fetch club health: $e');
      rethrow;
    }
  }

  // Member Engagement Data
  Future<Map<String, dynamic>> getMemberEngagementData(String clubId) async {
    try {
      final response = await http.post(
        Uri.parse('$apiUrl/track-member-engagement'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({'clubID': clubId}),
      );

      if (response.statusCode != 200) {
        throw Exception('Failed to fetch engagement data: ${response.body}');
      }

      final result = jsonDecode(response.body) as Map<String, dynamic>;
      return result['engagementData'] as Map<String, dynamic>;
    } catch (e) {
      debugPrint('Failed to fetch engagement data: $e');
      rethrow;
    }
  }

  // Retrieve all feedback for an event from Firestore
  Future<List<Map<String, dynamic>>> getFeedbackForEvent(String eventId) async {
    try {
      final snapshot = await FirebaseFirestore.instance
          .collection('events')
          .doc(eventId)
          .collection('feedback')
          .get();
      return snapshot.docs
          .map((doc) => {...doc.data(), 'feedbackID': doc.id})
          .toList();
    } catch (e) {
      debugPrint('Error fetching feedback for event $eventId: $e');
      return [];
    }
  }

  // Count 'like' engagements for an event
  Future<int> countLikes(String eventId) async {
    try {
      final snapshot = await FirebaseFirestore.instance
          .collection('events')
          .doc(eventId)
          .collection('engagements')
          .where('type', isEqualTo: 'like')
          .get();
      return snapshot.size;
    } catch (e) {
      debugPrint('Error counting likes for event $eventId: $e');
      return 0;
    }
  }

  // Save a CSV or text file to temp directory and return its path
  Future<String> saveTempFile(String filename, String content) async {
    final dir = await getTemporaryDirectory();
    final file = File('${dir.path}/$filename');
    await file.writeAsString(content);
    return file.path;
  }
}
