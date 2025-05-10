import 'dart:convert';

import 'package:http/http.dart' as http;

class RecommendationService {
  static const String baseUrl =
      'https://event-prediction-unihub-fb067f672467.herokuapp.com';

  static Future<List<String>> fetchRecommendedEvents(String userId) async {
    final response = await http.get(Uri.parse('$baseUrl/recommend/$userId'));

    if (response.statusCode == 200) {
      final jsonData = json.decode(response.body);
      return List<String>.from(jsonData['recommendedEvents']);
    } else {
      print(response.statusCode);
      throw Exception('Failed to load recommendations');
    }
  }

  static Future<List<String>> fetchPopularEvents() async {
    final response = await http.get(Uri.parse('$baseUrl/popular-events'));

    if (response.statusCode == 200) {
      final jsonData = json.decode(response.body);
      return List<String>.from(
          jsonData['popularEvents'].map((e) => e['eventID']));
    } else {
      throw Exception('Failed to load popular events');
    }
  }
}
