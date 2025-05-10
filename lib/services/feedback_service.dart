import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:http/http.dart' as http;

class FeedbackService {
  static const String apiUrl =
      'https://event-prediction-unihub-fb067f672467.herokuapp.com';

  // Trigger event report generation
  Future<void> generateEventReport(String eventId) async {
    try {
      // Call backend to generate report
      final response = await http.post(
        Uri.parse('$apiUrl/generate-event-report'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({'eventID': eventId}),
      );

      if (response.statusCode == 200) {
        final result = jsonDecode(response.body);
        final report = result['report'] as Map<String, dynamic>;

        // Update Firestore with flagged comments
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
        print("Event report generated for event $eventId");
      } else {
        final errorBody = jsonDecode(response.body);
        throw Exception(
            'Failed to generate report: ${errorBody['error'] ?? response.body}');
      }
    } catch (e) {
      print("Failed to generate report for event $eventId: $e");
      throw Exception('Failed to generate report: $e');
    }
  }

  // Get Event Performance Report
  Future<Map<String, dynamic>> getEventPerformanceReport(String eventId) async {
    try {
      final response = await http.post(
        Uri.parse('$apiUrl/generate-event-report'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({'eventID': eventId}),
      );

      if (response.statusCode == 200) {
        final result = jsonDecode(response.body);
        return result['report'] as Map<String, dynamic>;
      } else {
        print(
            'Response status: ${response.statusCode}, body: ${response.body}');
        throw Exception('Failed to fetch report: ${response.body}');
      }
    } catch (e) {
      print("Failed to fetch performance report for event $eventId: $e");
      throw Exception('Failed to fetch performance report: $e');
    }
  }

  // Get Club Health Dashboard
  Future<Map<String, dynamic>> getClubHealthReport(String clubId) async {
    try {
      final response = await http.post(
        Uri.parse('$apiUrl/generate-club-health'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({'clubID': clubId}),
      );

      if (response.statusCode == 200) {
        final result = jsonDecode(response.body);
        return result['report'] as Map<String, dynamic>;
      } else {
        print(
            'Response status: ${response.statusCode}, body: ${response.body}');
        throw Exception('Failed to fetch club health report: ${response.body}');
      }
    } catch (e) {
      print("Failed to fetch club health report for club $clubId: $e");
      throw Exception('Failed to fetch club health report: $e');
    }
  }

  // Get Club Member Engagement
  Future<Map<String, dynamic>> getMemberEngagementData(String clubId) async {
    try {
      final response = await http.post(
        Uri.parse('$apiUrl/track-member-engagement'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({'clubID': clubId}),
      );

      if (response.statusCode == 200) {
        final result = jsonDecode(response.body);
        return result['engagementData'] as Map<String, dynamic>;
      } else {
        print(
            'Response status: ${response.statusCode}, body: ${response.body}');
        throw Exception('Failed to fetch engagement data: ${response.body}');
      }
    } catch (e) {
      print("Failed to fetch engagement data for club $clubId: $e");
      throw Exception('Failed to fetch engagement data: $e');
    }
  }
}
