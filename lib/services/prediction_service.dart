import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

class PredictionService {
  // static const String apiUrl = 'https://61a9-2407-d000-a-b4fa-ac19-2a20-5bdc-c05d.ngrok-free.app';
  static const String apiUrl =
      'https://event-prediction-unihub-fb067f672467.herokuapp.com';

  Future<Map<String, dynamic>> makePrediction({
    required String eventDate,
    required String eventTime,
    required double duration, // Duration in hours
    required bool indoor,
    required String eventType,
    int? registrationLimit,
  }) async {
    try {
      // Parse eventDate and eventTime
      final startDateTime = DateTime.parse('$eventDate $eventTime');
      final endDateTime =
          startDateTime.add(Duration(minutes: (duration * 60).round()));

      // Format to ISO 8601 UTC
      final formattedEventDate = startDateTime.toUtc().toIso8601String();
      final formattedEndDate = endDateTime.toUtc().toIso8601String();

      final data = {
        'eventDate': formattedEventDate,
        'endDate': formattedEndDate,
        'duration': duration, // Include duration explicitly
        'eventType': eventType,
        'isIndoor': indoor,
        'registrationLimit': registrationLimit ?? 100,
      };
      print("Request Payload: $data");

      final response = await http
          .post(
            Uri.parse('$apiUrl/predict'),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode(data),
          )
          .timeout(const Duration(seconds: 10));

      if (response.statusCode == 200) {
        final result = jsonDecode(response.body);
        if (result['error'] != null) {
          throw Exception('Server error: ${result['error']}');
        }
        result['reasons'] ??= [];
        return result;
      } else {
        final errorBody = jsonDecode(response.body);
        throw Exception(
            'Failed to get prediction: ${errorBody['error'] ?? response.body}');
      }
    } catch (e) {
      throw Exception('Failed to make prediction: $e');
    }
  }

  Future<List<Map<String, dynamic>>> suggestTimeslot({
    required String eventDate,
    required String eventTime,
    required double duration,
    required bool indoor,
    required String eventType,
    int? registrationLimit,
  }) async {
    try {
      final startDateTime = DateTime.parse('$eventDate $eventTime');
      final endDateTime =
          startDateTime.add(Duration(minutes: (duration * 60).round()));
      final formattedEventDate = startDateTime.toUtc().toIso8601String();
      final formattedEndDate = endDateTime.toUtc().toIso8601String();

      final data = {
        'eventDate': formattedEventDate,
        'endDate': formattedEndDate,
        'duration': duration,
        'eventType': eventType,
        'isIndoor': indoor,
        'registrationLimit': registrationLimit ?? 100,
      };

      final response = await http
          .post(
            Uri.parse('$apiUrl/suggest'),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode(data),
          )
          .timeout(const Duration(seconds: 10));

      if (response.statusCode == 200) {
        final result = jsonDecode(response.body);
        if (result['timeslots'] != null) {
          final timeslots =
              List<Map<String, dynamic>>.from(result['timeslots']);
          for (var timeslot in timeslots) {
            timeslot['reasons'] ??= [];
          }
          return timeslots;
        }
        return [];
      } else {
        final errorBody = jsonDecode(response.body);
        throw Exception(
            'Failed to suggest timeslot: ${errorBody['error'] ?? response.body}');
      }
    } catch (e) {
      throw Exception('Failed to suggest timeslot: $e');
    }
  }
}
