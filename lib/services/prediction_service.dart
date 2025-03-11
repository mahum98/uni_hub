import 'dart:convert';
import 'package:http/http.dart' as http;

class PredictionService {
  //static const String _apiUrl = 'https://4810-2407-d000-a-5652-f1d0-a523-db4f-e77.ngrok-free.app';
  static const String apiUrl = 'https://event-prediction-unihub-fb067f672467.herokuapp.com';

  Future<Map<String, dynamic>> makePrediction({
    required String eventDate,
    required String eventTime,
    required double duration,
    required bool indoorOutdoor,
    required String eventType,
    int? registrationLimit, // Optional, can be null
  }) async {
    try {
      // Validate inputs
      if (!RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(eventDate)) {
        throw Exception('Invalid eventDate format. Use YYYY-MM-DD.');
      }
      if (!RegExp(r'^\d{2}:\d{2}:\d{2}$').hasMatch(eventTime)) {
        throw Exception('Invalid eventTime format. Use HH:MM:SS.');
      }
      if (duration <= 0) {
        throw Exception('Duration must be positive.');
      }

      // Handle registrationLimit with default if null or invalid
      final effectiveRegistrationLimit = registrationLimit ?? 500; // Default to 500 if null
      print("Effective Registration Limit: $effectiveRegistrationLimit");

      final data = {
        'eventDate': eventDate,
        'eventTime': eventTime,
        'duration': duration,
        'indoorOutdoor': indoorOutdoor,
        'eventType': eventType,
        'registrationLimit': effectiveRegistrationLimit, // Always send a valid integer
      };
      print("Request Payload: $data");

      final response = await http.post(
        Uri.parse('$apiUrl/predict'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode(data),
      ).timeout(const Duration(seconds: 10)); // Add timeout

      if (response.statusCode == 200) {
        final result = jsonDecode(response.body);
        if (result is Map<String, dynamic> && result.containsKey('predicted_attendance')) {
          return result;
        } else {
          throw Exception('Invalid response format: ${response.body}');
        }
      } else {
        throw Exception('Failed to get prediction: ${response.statusCode} - ${response.body}');
      }
    } catch (e) {
      throw Exception('Failed to make prediction: $e');
    }
  }


  Future<List<Map<String, dynamic>>> suggestTimeslot({
    required double duration,
    required bool indoorOutdoor,
    required String eventType,
    int? registrationLimit,
    String? eventDate,
    String? eventTime,
  }) async {
    try {
      if (duration <= 0) {
        throw Exception('Duration must be positive.');
      }

      final data = {
        'eventDate': eventDate ?? DateTime.now().toIso8601String().split('T')[0],
        'eventTime': eventTime ?? "00:00:00",
        'duration': duration,
        'indoorOutdoor': indoorOutdoor,
        'eventType': eventType,
        'registrationLimit': registrationLimit,
      };

      final response = await http.post(
        Uri.parse('$apiUrl/suggest'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode(data),
      ).timeout(const Duration(seconds: 10));

      if (response.statusCode == 200) {
        final result = jsonDecode(response.body);
        if (result is Map<String, dynamic> && result.containsKey('timeslots')) {
          return List<Map<String, dynamic>>.from(result['timeslots']);
        } else {
          return []; // Return empty list for invalid response
        }
      } else {
        throw Exception('Failed to suggest timeslot: ${response.statusCode} - ${response.body}');
      }
    } catch (e) {
      throw Exception('Failed to suggest timeslot: $e');
    }
  }
  }