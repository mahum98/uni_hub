import 'dart:convert';

import 'package:http/http.dart' as http;

class RecommendationService {
  static const String baseUrl = //'http://192.168.18.129:5000';
      // 'https://event-prediction-unihub-fb067f672467.herokuapp.com';
      'https://uni-hub-backend-e111cbe71dfd.herokuapp.com/';

  static Future<Map<String, List<String>>> fetchFeed(String userId) async {
    final response = await http.get(Uri.parse('$baseUrl/feed/$userId'));
    if (response.statusCode == 200) {
      final jsonData = json.decode(response.body);
      return {
        'personalized': List<String>.from(jsonData['personalized']),
        'popular': List<String>.from(jsonData['popular']),
        'latest': List<String>.from(jsonData['latest']),
      };
    } else {
      throw Exception('Failed to load feed data');
    }
  }

  static Future<List<Map<String, dynamic>>>
      fetchPopularEventsWithCounts() async {
    final response =
        await http.get(Uri.parse('$baseUrl/popular-events?raw=true'));
    if (response.statusCode == 200) {
      return List<Map<String, dynamic>>.from(json.decode(response.body));
    } else {
      throw Exception('Failed to load detailed popular events');
    }
  }
}
