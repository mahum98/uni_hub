import 'dart:convert';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:uni_hub/components/event.dart';
import 'package:uni_hub/services/feedback_service.dart';
import 'package:uni_hub/pages/events/engagement.dart';

class EventMetricsPage extends StatefulWidget {
  final Event event;

  const EventMetricsPage({Key? key, required this.event}) : super(key: key);

  @override
  State<EventMetricsPage> createState() => _EventMetricsPageState();
}

class _EventMetricsPageState extends State<EventMetricsPage> {
  bool _isLoading = false;
  List<Map<String, dynamic>> _feedbackList = [];
  int _likeCount = 0;
  int _totalEngagedUsers = 0;
  int _registeredUsersCount = 0;
  Map<String, dynamic>? _eventPerformanceReport;

  @override
  void initState() {
    super.initState();
    _fetchMetrics();
    _fetchEventPerformanceReport();
  }

  Future<void> _fetchMetrics() async {
    setState(() => _isLoading = true);
    try {
      final registeredCount = await _getRegisteredUsersCount();
      await FeedbackService().generateEventReport(widget.event.eventID);
      final feedback = await EventCollection().getFeedbackForEvent(widget.event.eventID);
      final likeCount = await EngagementsCollection().countEngagementsByType(
        eventID: widget.event.eventID,
        engagementType: 'like',
      );

      setState(() {
        _registeredUsersCount = registeredCount;
        _feedbackList = feedback;
        _likeCount = likeCount;
        _totalEngagedUsers = likeCount;
        _isLoading = false;
      });
    } catch (e) {
      setState(() => _isLoading = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error fetching metrics: $e'), backgroundColor: Colors.red),
      );
    }
  }
  Future<void> _fetchEventPerformanceReport() async {
    setState(() => _isLoading = true);
    try {
      final report = await FeedbackService().getEventPerformanceReport(widget.event.eventID);
      setState(() {
        _eventPerformanceReport = report;
        _isLoading = false;
      });
    } catch (e) {
      setState(() => _isLoading = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error fetching event report: $e'), backgroundColor: Colors.red),
      );
    }
  }

  Future<int> _getRegisteredUsersCount() async {
    final snapshot = await FirebaseFirestore.instance
        .collection('events')
        .doc(widget.event.eventID)
        .collection('registeredUsers')
        .get();
    return snapshot.size;
  }

  void _showCommentsDialog(String keyword) {
    final comments = _eventPerformanceReport?['keyword_feedback_map'][keyword] as List<dynamic>? ?? [];
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Comments for "$keyword"'),
        content: SizedBox(
          width: double.maxFinite,
          height: 300,
          child: comments.isEmpty
              ? const Center(child: Text('No comments found.'))
              : ListView.builder(
            itemCount: comments.length,
            itemBuilder: (context, index) {
              final comment = comments[index]['comment'] as String;
              return ListTile(
                title: Text(comment),
                dense: true,
              );
            },
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('Metrics: ${widget.event.eventName}'),
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : SingleChildScrollView(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ElevatedButton(
              onPressed: _fetchEventPerformanceReport,
              child: const Text('Generate Event Analysis'),
            ),
            const SizedBox(height: 16),
            if (_eventPerformanceReport != null) _buildEventPerformanceSection(),
            _buildAttendanceSection(),
            const SizedBox(height: 16),
            _buildEngagementSection(),
            const SizedBox(height: 16),
            _buildFeedbackSection(),
          ],
        ),
      ),
    );
  }

  Widget _buildEventPerformanceSection() {
    final attendanceRate = _eventPerformanceReport?['attendance_percentage']?.toDouble() ?? 0.0;
    final feedbackSummary = _eventPerformanceReport?['feedback_summary'] ?? 'N/A';
    final flaggedComments = _eventPerformanceReport?['flagged_comments'] as List<dynamic>? ?? [];
    final topKeywords = _eventPerformanceReport?['top_keywords'] as List<dynamic>? ?? [];
    final averageRating = _eventPerformanceReport?['average_rating']?.toDouble() ?? null;
    final topWords = _eventPerformanceReport?['top_words'] as List<dynamic>? ?? [];
    final sentimentDistribution = _eventPerformanceReport?['sentiment_distribution'] as Map<String, dynamic>? ?? {};
    final attendanceCounts = _eventPerformanceReport?['attendance_counts'] as Map<String, dynamic>? ?? {};
    final ratingDistribution = _eventPerformanceReport?['rating_distribution'] as Map<String, dynamic>? ?? {};
    final keywordFeedbackMap = _eventPerformanceReport?['keyword_feedback_map'] as Map<String, dynamic>? ?? {};

    // Colors for charts
    final chartColors = [Colors.blue, Colors.green, Colors.orange, Colors.purple, Colors.red];

    // Sentiment Distribution Pie Chart
    final sentimentSections = sentimentDistribution.entries.map((e) {
      final index = sentimentDistribution.keys.toList().indexOf(e.key);
      return PieChartSectionData(
        value: e.value.toDouble(),
        color: chartColors[index % chartColors.length],
        title: '${e.key}\n${e.value.toStringAsFixed(1)}%',
        radius: 60,
        titleStyle: const TextStyle(fontSize: 12, color: Colors.white),
      );
    }).toList();

    // Attendance vs. Registration Bar Chart
    final attendanceBars = [
      BarChartGroupData(
        x: 0,
        barRods: [
          BarChartRodData(
            toY: (attendanceCounts['registered'] ?? 0).toDouble(),
            color: Colors.blue,
            width: 20,
          ),
        ],
      ),
      BarChartGroupData(
        x: 1,
        barRods: [
          BarChartRodData(
            toY: (attendanceCounts['attended'] ?? 0).toDouble(),
            color: Colors.green,
            width: 20,
          ),
        ],
      ),
    ];

    // Rating Distribution Bar Chart
    final ratingBars = ratingDistribution.entries.map((e) {
      final index = int.parse(e.key) - 1;
      return BarChartGroupData(
        x: index,
        barRods: [
          BarChartRodData(
            toY: e.value.toDouble(),
            color: chartColors[index % chartColors.length],
            width: 15,
          ),
        ],
      );
    }).toList();

    // Keyword Frequency Bar Chart (existing)
    final keywordBars = topKeywords.asMap().entries.map((entry) {
      final index = entry.key;
      final keyword = entry.value;
      final count = (keywordFeedbackMap[keyword] as List<dynamic>?)?.length.toDouble() ?? 0.0;
      return BarChartGroupData(
        x: index,
        barRods: [
          BarChartRodData(
            toY: count,
            color: chartColors[index % chartColors.length],
            width: 20,
          ),
        ],
      );
    }).toList();

    return Card(
      elevation: 4,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Event Analysis Report',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            Text('Attendance Rate: ${attendanceRate.toStringAsFixed(1)}%'),
            Text('Feedback Summary: $feedbackSummary'),
            if (averageRating != null) Text('Average Rating: ${averageRating.toStringAsFixed(1)}/5'),
            Text('Top Words: ${topWords.join(', ')}'),
            const SizedBox(height: 16),
            // Sentiment Distribution
            const Text('Sentiment Distribution:', style: TextStyle(fontWeight: FontWeight.bold)),
            SizedBox(
              height: 200,
              child: sentimentSections.isEmpty
                  ? const Center(child: Text('No sentiment data'))
                  : PieChart(
                PieChartData(
                  sections: sentimentSections,
                  centerSpaceRadius: 40,
                  sectionsSpace: 2,
                ),
              ),
            ),
            const SizedBox(height: 16),
            // Attendance vs. Registration
            const Text('Attendance vs. Registration:', style: TextStyle(fontWeight: FontWeight.bold)),
            SizedBox(
              height: 200,
              child: attendanceBars.isEmpty
                  ? const Center(child: Text('No attendance data'))
                  : BarChart(
                BarChartData(
                  barGroups: attendanceBars,
                  titlesData: FlTitlesData(
                    bottomTitles: AxisTitles(
                      sideTitles: SideTitles(
                        showTitles: true,
                        getTitlesWidget: (value, meta) => Text(
                          value == 0 ? 'Registered' : 'Attended',
                          style: const TextStyle(fontSize: 12),
                        ),
                      ),
                    ),
                    leftTitles: AxisTitles(sideTitles: SideTitles(showTitles: true, reservedSize: 40)),
                    topTitles: AxisTitles(sideTitles: SideTitles(showTitles: false)),
                    rightTitles: AxisTitles(sideTitles: SideTitles(showTitles: false)),
                  ),
                  borderData: FlBorderData(show: false),
                  gridData: FlGridData(show: false),
                ),
              ),
            ),
            const SizedBox(height: 16),
            // Rating Distribution
            const Text('Rating Distribution:', style: TextStyle(fontWeight: FontWeight.bold)),
            SizedBox(
              height: 200,
              child: ratingBars.isEmpty
                  ? const Center(child: Text('No rating data'))
                  : BarChart(
                BarChartData(
                  barGroups: ratingBars,
                  titlesData: FlTitlesData(
                    bottomTitles: AxisTitles(
                      sideTitles: SideTitles(
                        showTitles: true,
                        getTitlesWidget: (value, meta) => Text('${value.toInt() + 1}★', style: const TextStyle(fontSize: 12)),
                      ),
                    ),
                    leftTitles: AxisTitles(sideTitles: SideTitles(showTitles: true, reservedSize: 40)),
                    topTitles: AxisTitles(sideTitles: SideTitles(showTitles: false)),
                    rightTitles: AxisTitles(sideTitles: SideTitles(showTitles: false)),
                  ),
                  borderData: FlBorderData(show: false),
                  gridData: FlGridData(show: false),
                ),
              ),
            ),
            const SizedBox(height: 16),
            // Keyword Frequency
            const Text('Keyword Frequency:', style: TextStyle(fontWeight: FontWeight.bold)),
            SizedBox(
              height: 200,
              child: keywordBars.isEmpty
                  ? const Center(child: Text('No keyword data'))
                  : BarChart(
                BarChartData(
                  barGroups: keywordBars,
                  titlesData: FlTitlesData(
                    bottomTitles: AxisTitles(
                      sideTitles: SideTitles(
                        showTitles: true,
                        getTitlesWidget: (value, meta) {
                          final index = value.toInt();
                          if (index < topKeywords.length) {
                            return Text(topKeywords[index], style: const TextStyle(fontSize: 12));
                          }
                          return const Text('');
                        },
                      ),
                    ),
                    leftTitles: AxisTitles(sideTitles: SideTitles(showTitles: true, reservedSize: 40)),
                    topTitles: AxisTitles(sideTitles: SideTitles(showTitles: false)),
                    rightTitles: AxisTitles(sideTitles: SideTitles(showTitles: false)),
                  ),
                  borderData: FlBorderData(show: false),
                  gridData: FlGridData(show: false),
                ),
              ),
            ),
            const SizedBox(height: 16),
            const Text('Feedback Tags:', style: TextStyle(fontWeight: FontWeight.bold)),
            Wrap(
              spacing: 8,
              children: topKeywords.map((keyword) => ActionChip(
                label: Text(keyword),
                onPressed: () => _showCommentsDialog(keyword),
              )).toList(),
            ),
            const SizedBox(height: 8),
            if (flaggedComments.isNotEmpty)
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Flagged Comments:', style: TextStyle(fontWeight: FontWeight.bold)),
                  ...flaggedComments.map((id) => Text('- $id')).toList(),
                ],
              )
            else
              const Text('No flagged comments.'),
          ],
        ),
      ),
    );
  }

  Widget _buildAttendanceSection() {
    final registered = _registeredUsersCount;
    final attended = widget.event.attendance;
    final turnoutPercent = registered > 0 ? (attended / registered) * 100 : 0;

    return Card(
      elevation: 4,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Attendance',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            Text('Registered Users: $registered'),
            Text('Attended: $attended'),
            Text('Turnout: ${turnoutPercent.toStringAsFixed(1)}%'),
          ],
        ),
      ),
    );
  }

  Widget _buildEngagementSection() {
    final registered = _registeredUsersCount;
    final likePercent = registered > 0 ? (_likeCount / registered) * 100 : 0;

    return Card(
      elevation: 4,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Engagement',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            Text('Likes: $_likeCount'),
            Text('Percentage Liked: ${likePercent.toStringAsFixed(1)}%'),
          ],
        ),
      ),
    );
  }

  Widget _buildFeedbackSection() {
    if (_feedbackList.isEmpty) {
      return const Card(
        child: Padding(
          padding: EdgeInsets.all(16.0),
          child: Text('No feedback available.'),
        ),
      );
    }

    final avgRating = _feedbackList.isNotEmpty
        ? _feedbackList.map((f) => f['rating'] as int).reduce((a, b) => a + b) / _feedbackList.length
        : 0.0;
    final orgRatings = {'Yes': 0, 'Somewhat': 0, 'No': 0};
    for (var feedback in _feedbackList) {
      final rating = feedback['organizationRating'] as String;
      orgRatings[rating] = (orgRatings[rating] ?? 0) + 1;
    }

    return Column(
      children: [
        Card(
          elevation: 4,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          child: Padding(
            padding: const EdgeInsets.all(16.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Feedback Analysis',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 8),
                Text('Average Rating: ${avgRating.toStringAsFixed(1)}/5'),
                const SizedBox(height: 16),
                SizedBox(
                  height: 150,
                  child: PieChart(
                    PieChartData(
                      sections: [
                        PieChartSectionData(
                          value: orgRatings['Yes']!.toDouble(),
                          color: Colors.green,
                          title: 'Yes',
                          radius: 50,
                          titleStyle: const TextStyle(color: Colors.white),
                        ),
                        PieChartSectionData(
                          value: orgRatings['Somewhat']!.toDouble(),
                          color: Colors.orange,
                          title: 'Somewhat',
                          radius: 50,
                          titleStyle: const TextStyle(color: Colors.white),
                        ),
                        PieChartSectionData(
                          value: orgRatings['No']!.toDouble(),
                          color: Colors.red,
                          title: 'No',
                          radius: 50,
                          titleStyle: const TextStyle(color: Colors.white),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}