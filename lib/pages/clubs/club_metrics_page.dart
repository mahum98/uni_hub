import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:uni_hub/components/event.dart';
import 'package:uni_hub/services/feedback_service.dart';
import 'package:uni_hub/pages/events/engagement.dart';

class ClubMetricsPage extends StatefulWidget {
  final String clubId;

  const ClubMetricsPage({Key? key, required this.clubId}) : super(key: key);

  @override
  State<ClubMetricsPage> createState() => _ClubMetricsPageState();
}

class _ClubMetricsPageState extends State<ClubMetricsPage> {
  bool _isLoading = false;
  List<Map<String, dynamic>> _allFeedback = [];
  int _totalLikes = 0;
  int _totalMembers = 0;
  List<Event> _events = [];

  @override
  void initState() {
    super.initState();
    _fetchClubMetrics();
  }

  Future<void> _fetchClubMetrics() async {
    setState(() => _isLoading = true);
    try {
// Fetch events for the club
      final snapshot = await FirebaseFirestore.instance
          .collection('events')
          .where('clubID', isEqualTo: widget.clubId)
          .get();
      final events =
          snapshot.docs.map((doc) => Event.fromFirestore(doc)).toList();

// Analyze feedback for all events and fetch updated feedback
      List<Map<String, dynamic>> allFeedback = [];
      for (var event in events) {
        await FeedbackService().analyzeFeedback(event.eventID);
        final feedback =
            await EventCollection().getFeedbackForEvent(event.eventID);
        allFeedback.addAll(feedback);
      }

// Fetch engagement (likes) for all events
      int likes = 0;
      for (var event in events) {
        final likeCount = await EngagementsCollection().countEngagementsByType(
          eventID: event.eventID,
          engagementType: 'like',
        );
        likes += likeCount;
      }

// Fetch club document to get memberCount
      final clubDoc = await FirebaseFirestore.instance
          .collection('clubs')
          .doc(widget.clubId)
          .get();
      final memberCount = clubDoc.data()?['memberCount'] as int? ?? 0;

      setState(() {
        _events = events;
        _allFeedback = allFeedback;
        _totalLikes = likes;
        _totalMembers = memberCount; // Use memberCount from club document
        _isLoading = false;
      });
    } catch (e) {
      setState(() => _isLoading = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
            content: Text('Error fetching club metrics: $e'),
            backgroundColor: Colors.red),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Club Metrics'),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: _isLoading ? null : _fetchClubMetrics,
            tooltip: 'Refresh Metrics',
          ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : SingleChildScrollView(
              padding: const EdgeInsets.all(16.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildMembershipSection(),
                  const SizedBox(height: 16),
                  _buildEngagementSection(),
                  const SizedBox(height: 16),
                  _buildFeedbackSection(),
                ],
              ),
            ),
    );
  }

  Widget _buildMembershipSection() {
    return Card(
      elevation: 4,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Membership',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            Text('Total Members: $_totalMembers'),
          ],
        ),
      ),
    );
  }

  Widget _buildEngagementSection() {
    return Card(
      elevation: 4,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Engagement Across Events',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            Text('Total Likes: $_totalLikes'),
// Add comments and shares if available
          ],
        ),
      ),
    );
  }

  Widget _buildFeedbackSection() {
    if (_allFeedback.isEmpty) {
      return const Card(
        child: Padding(
          padding: EdgeInsets.all(16.0),
          child: Text('No feedback available.'),
        ),
      );
    }

    final avgRating = _allFeedback.isNotEmpty
        ? _allFeedback.map((f) => f['rating'] as int).reduce((a, b) => a + b) /
            _allFeedback.length
        : 0.0;
    final orgRatings = {'Yes': 0, 'Somewhat': 0, 'No': 0};
    final sentiment = {'Positive': 0, 'Negative': 0, 'Neutral': 0};
    int flaggedCount = 0;
    for (var feedback in _allFeedback) {
      final orgRating = feedback['organizationRating'] as String;
      final label = feedback['commentLabel'] as String? ?? 'Neutral';
      orgRatings[orgRating] = (orgRatings[orgRating] ?? 0) + 1;
      sentiment[label] = (sentiment[label] ?? 0) + 1;
      if (feedback['isFlagged'] == true) flaggedCount++;
    }

    final totalFeedback = _allFeedback.length;
    final poorOrgPercent =
        ((orgRatings['No']! + orgRatings['Somewhat']!) / totalFeedback) * 100;

    return Column(
      children: [
        Card(
          elevation: 4,
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          child: Padding(
            padding: const EdgeInsets.all(16.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Feedback Across Events',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 8),
                Text('Average Rating: ${avgRating.toStringAsFixed(1)}/5'),
                Text('Flagged Feedback: $flaggedCount'),
                const SizedBox(height: 16),
                const Text('Organization Rating Distribution'),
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
                const SizedBox(height: 16),
                const Text('Sentiment Distribution'),
                SizedBox(
                  height: 150,
                  child: PieChart(
                    PieChartData(
                      sections: [
                        PieChartSectionData(
                          value: sentiment['Positive']!.toDouble(),
                          color: Colors.green,
                          title: 'Positive',
                          radius: 50,
                          titleStyle: const TextStyle(color: Colors.white),
                        ),
                        PieChartSectionData(
                          value: sentiment['Neutral']!.toDouble(),
                          color: Colors.grey,
                          title: 'Neutral',
                          radius: 50,
                          titleStyle: const TextStyle(color: Colors.white),
                        ),
                        PieChartSectionData(
                          value: sentiment['Negative']!.toDouble(),
                          color: Colors.red,
                          title: 'Negative',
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
        const SizedBox(height: 16),
        Card(
          elevation: 4,
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          child: Padding(
            padding: const EdgeInsets.all(16.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Key Focus Areas',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 8),
                if (poorOrgPercent > 30)
                  const Text(
                    '• Organization Issues: Many attendees rated events as poorly organized. Focus on improving event planning and communication.',
                    style: TextStyle(color: Colors.red),
                  ),
                if (flaggedCount > 0)
                  Text(
                    '• Flagged Feedback: $flaggedCount feedback entries are flagged for inappropriate content. Review and address these concerns.',
                    style: const TextStyle(color: Colors.red),
                  ),
                if (poorOrgPercent <= 30 && flaggedCount == 0)
                  const Text('• No critical issues identified.'),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
        Card(
          elevation: 4,
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          child: Padding(
            padding: const EdgeInsets.all(16.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Recent Feedback',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 8),
                ..._allFeedback.take(5).map((feedback) => ListTile(
                      title: Text('Rating: ${feedback['rating']}/5'),
                      subtitle: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                              'Organization: ${feedback['organizationRating']}'),
                          Text('Comment: ${feedback['comment'] ?? 'None'}'),
                          Text(
                              'Label: ${feedback['commentLabel'] ?? 'Pending'}'),
                        ],
                      ),
                      trailing: feedback['isFlagged'] == true
                          ? const Icon(Icons.flag, color: Colors.red)
                          : null,
                    )),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
