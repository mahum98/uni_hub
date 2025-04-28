import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:http/http.dart' as http;

class FeedbackService {
  static const String apiUrl =
      'https://event-prediction-unihub-fb067f672467.herokuapp.com';

  // Analyze feedback for an event and update Firestore
  Future<void> analyzeFeedback(String eventId) async {
    try {
      final eventsRef = FirebaseFirestore.instance.collection('events');
      final feedbackDocs = await eventsRef
          .doc(eventId)
          .collection('Feedback')
          .where('commentLabel', isEqualTo: 'pending')
          .get();

      if (feedbackDocs.docs.isEmpty) {
        print("No pending feedback to analyze for event $eventId");
        return;
      }

      final feedbackList = feedbackDocs.docs.map((doc) {
        final data = doc.data();
        // Convert Firestore timestamps to a serializable format (e.g., ISO 8601 string)
        final timestamp = data['timestamp'] is Timestamp
            ? (data['timestamp'] as Timestamp).toDate().toIso8601String()
            : null;
        return {
          'feedbackID': doc.id,
          'comment': data['comment'] as String,
          'timestamp': timestamp,
          // Include timestamp as a string (optional, if needed by API)
        };
      }).toList();

      final response = await http.post(
        Uri.parse('$apiUrl/analyze-feedback'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({'feedback': feedbackList}),
      );

      if (response.statusCode == 200) {
        final result = jsonDecode(response.body);
        final analyzedFeedback =
            List<Map<String, dynamic>>.from(result['analyzedFeedback']);

        final batch = FirebaseFirestore.instance.batch();
        for (var feedback in analyzedFeedback) {
          final feedbackId = feedback['feedbackID'] as String;
          final commentLabel = feedback['commentLabel'] as String;
          final isFlagged = feedback['isFlagged'] as bool;

          final feedbackRef =
              eventsRef.doc(eventId).collection('Feedback').doc(feedbackId);
          batch.update(feedbackRef, {
            'commentLabel': commentLabel,
            'isFlagged': isFlagged,
          });

          if (isFlagged) {
            final reportRef =
                FirebaseFirestore.instance.collection('Reports').doc();
            batch.set(reportRef, {
              'reporterID': 'system',
              'targetID': feedbackId,
              'targetType': 'Feedback',
              'eventID': eventId,
              'description': 'Auto-flagged due to inappropriate content',
              'timestamp': FieldValue.serverTimestamp(),
              // This stays in Firestore, not sent to API
            });
          }
        }

        await batch.commit();
        print("Feedback analysis completed for event $eventId");
      } else {
        final errorBody = jsonDecode(response.body);
        throw Exception(
            'Failed to analyze feedback: ${errorBody['error'] ?? response.body}');
      }
    } catch (e) {
      print("Failed to analyze feedback for event $eventId: $e");
      throw Exception('Failed to analyze feedback: $e');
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
        print('Response status: ${response.statusCode}');
        print('Response body: ${response.body}');
        throw Exception(
            'Failed to fetch report: ${response.statusCode} - ${response.body}');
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
        print('Response status: ${response.statusCode}');
        print('Response body: ${response.body}');
        throw Exception(
            'Failed to fetch club health report: ${response.statusCode} - ${response.body}');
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
        print('Response status: ${response.statusCode}');
        print('Response body: ${response.body}');
        throw Exception(
            'Failed to fetch member engagement data: ${response.statusCode} - ${response.body}');
      }
    } catch (e) {
      print("Failed to fetch engagement data for club $clubId: $e");
      throw Exception('Failed to fetch engagement data: $e');
    }
  }
}
