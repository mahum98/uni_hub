import 'dart:convert';
import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';

class FeedbackService {
  static const String apiUrl = //'http://192.168.18.129:5000';
      // 'https://event-prediction-unihub-fb067f672467.herokuapp.com';
      'https://uni-hub-backend-e111cbe71dfd.herokuapp.com/';

  // Trigger event report generation
  Future<void> generateEventReport(String eventId) async {
    try {
      final response = await http.post(
        Uri.parse('$apiUrl/analytics/generate-event-report'),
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
      final uri = Uri.parse('$apiUrl/analytics/generate-event-report');

      final response = await http.post(
        uri,
        headers: {
          'Accept': 'application/json',
          'Content-Type': 'application/json',
        },
        body: jsonEncode({'eventID': eventId}),
      );

      if (response.statusCode == 200) {
        final result = jsonDecode(response.body) as Map<String, dynamic>;
        return result['report'] as Map<String, dynamic>;
      } else {
        debugPrint('Server responded with status ${response.statusCode}');
        debugPrint('Body: ${response.body}');
        throw Exception('Failed to fetch report');
      }
    } catch (e) {
      debugPrint('Error fetching performance report: $e');
      rethrow;
    }
  }

  // Club Health Dashboard
  Future<Map<String, dynamic>> getClubHealthReport(String clubId) async {
    try {
      debugPrint(
          'Sending POST to $apiUrl/analytics/generate-club-health with clubID: $clubId');
      final response = await http
          .post(
            Uri.parse('$apiUrl/analytics/generate-club-health'),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({'clubID': clubId}),
          )
          .timeout(const Duration(seconds: 10)); // Add timeout

      debugPrint(
          'Response status: ${response.statusCode}, body: ${response.body}');
      if (response.statusCode != 200) {
        throw Exception(
            'Failed to fetch club health: ${response.statusCode} - ${response.body}');
      }

      final result = jsonDecode(response.body) as Map<String, dynamic>;
      return result['report'] as Map<String, dynamic>;
    } catch (e) {
      debugPrint('Failed to fetch club health: $e');
      // Fallback to mock data if server is unavailable
      return {
        'new_members_last_30_days': 5,
        'events_hosted_last_30_days': 2,
        'average_turnout_percentage': 75.5,
        'task_completion_rate': 90.0,
        'member_engagement_score': 85.0,
      };
    }
  }

  // Feedback Tag Cloud
  Future<Map<String, dynamic>> getFeedbackTagCloud() async {
    try {
      final response = await http.get(
        Uri.parse('$apiUrl/analytics/feedback-tag-cloud'),
        headers: {'Content-Type': 'application/json'},
      );

      if (response.statusCode != 200) {
        throw Exception('Failed to fetch tag cloud: ${response.body}');
      }

      final result = jsonDecode(response.body) as Map<String, dynamic>;
      return result;
    } catch (e) {
      debugPrint('Failed to fetch tag cloud: $e');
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
