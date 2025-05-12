import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:uni_hub/components/event.dart';
import 'package:uni_hub/services/feedback_service.dart';

class ClubMetricsPage extends StatefulWidget {
  final String clubId;

  const ClubMetricsPage({Key? key, required this.clubId}) : super(key: key);

  @override
  State<ClubMetricsPage> createState() => _ClubMetricsPageState();
}

class _ClubMetricsPageState extends State<ClubMetricsPage> {
  bool _isLoading = false;
  Map<String, dynamic>? _clubHealthData;
  Map<String, dynamic>? _memberEngagementData;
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
      // 1. Club health & engagement
      _clubHealthData =
          await FeedbackService().getClubHealthReport(widget.clubId);
      _memberEngagementData =
          await FeedbackService().getMemberEngagementData(widget.clubId);

      // 2. Load all events for this club
      final eventSnap = await FirebaseFirestore.instance
          .collection('events')
          .where('clubID', isEqualTo: widget.clubId)
          .get();
      _events = eventSnap.docs.map((d) => Event.fromFirestore(d)).toList();

      // 3. Aggregate feedback & likes
      List<Map<String, dynamic>> feedbacks = [];
      int likes = 0;
      for (var e in _events) {
        final fb = await FeedbackService().getFeedbackForEvent(e.eventID);
        feedbacks.addAll(fb);
        likes += await FeedbackService().countLikes(e.eventID);
      }

      // 4. Member count
      final clubDoc = await FirebaseFirestore.instance
          .collection('clubs')
          .doc(widget.clubId)
          .get();
      _totalMembers = clubDoc.data()?['memberCount'] ?? 0;

      setState(() {
        _allFeedback = feedbacks;
        _totalLikes = likes;
        _isLoading = false;
      });
    } catch (e) {
      setState(() {
        _isLoading = false;
      });
      print(e);

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Error fetching metrics: $e'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Club Health Dashboard'),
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
                  if (_clubHealthData != null) _buildClubHealthSummary(),
                  const SizedBox(height: 16),
                  if (_memberEngagementData != null)
                    _buildMemberEngagementSection(),
                  const SizedBox(height: 16),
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

  Widget _buildClubHealthSummary() {
    final newMembers = _clubHealthData?['new_members_last_30_days'] ?? 0;
    final eventsHosted = _clubHealthData?['events_hosted_last_30_days'] ?? 0;
    final avgTurnout = _clubHealthData?['average_turnout_percentage'] ?? 0.0;
    final taskCompletion = _clubHealthData?['task_completion_rate'] ?? 0.0;

    return Card(
      elevation: 4,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Club Health Summary',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
            const SizedBox(height: 8),
            Text('New Members (30 days): $newMembers'),
            Text('Events Hosted (30 days): $eventsHosted'),
            Text('Average Turnout: ${avgTurnout.toStringAsFixed(1)}%'),
            Text('Task Completion Rate: ${taskCompletion.toStringAsFixed(1)}%'),
          ],
        ),
      ),
    );
  }

  Widget _buildMemberEngagementSection() {
    final active = _memberEngagementData?['active_members']?.length ?? 0;
    final inactive = _memberEngagementData?['inactive_members']?.length ?? 0;

    final sections = [
      PieChartSectionData(
        value: active.toDouble(),
        color: Colors.green,
        title: 'Active\n$active',
        radius: 50,
        titleStyle: const TextStyle(color: Colors.white, fontSize: 12),
      ),
      PieChartSectionData(
        value: inactive.toDouble(),
        color: Colors.red,
        title: 'Inactive\n$inactive',
        radius: 50,
        titleStyle: const TextStyle(color: Colors.white, fontSize: 12),
      ),
    ];

    return Card(
      elevation: 4,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Member Engagement',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
            const SizedBox(height: 8),
            SizedBox(
              height: 200,
              child: PieChart(
                PieChartData(
                  sections: sections,
                  centerSpaceRadius: 40,
                  sectionsSpace: 2,
                ),
              ),
            ),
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
            const Text('Membership',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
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
            const Text('Event Engagement',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
            const SizedBox(height: 8),
            Text('Total Likes Across Events: $_totalLikes'),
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

    final avgRating =
        _allFeedback.map((f) => f['rating'] as int).reduce((a, b) => a + b) /
            _allFeedback.length;
    final flaggedCount =
        _allFeedback.where((f) => f['isFlagged'] == true).length;

    return Card(
      elevation: 4,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Feedback Analysis',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
            const SizedBox(height: 8),
            Text('Average Rating: ${avgRating.toStringAsFixed(1)}/5'),
            Text('Flagged Feedbacks: $flaggedCount'),
          ],
        ),
      ),
    );
  }
}
