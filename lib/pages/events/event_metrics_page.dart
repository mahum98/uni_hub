import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:uni_hub/components/event.dart';
import 'package:uni_hub/pages/events/engagement.dart';
import 'package:uni_hub/services/feedback_service.dart';

class EventMetricsPage extends StatefulWidget {
  final Event event;

  const EventMetricsPage({Key? key, required this.event}) : super(key: key);

  @override
  State<EventMetricsPage> createState() => _EventMetricsPageState();
}

class _EventMetricsPageState extends State<EventMetricsPage>
    with SingleTickerProviderStateMixin {
  bool _isLoading = false;
  Map<String, dynamic>? _eventPerformanceReport;
  int _registeredUsersCount = 0;
  int _likeCount = 0;

  @override
  void initState() {
    super.initState();
    _fetchMetrics();
    _fetchEventPerformanceReport();
  }

  Future<void> _fetchMetrics() async {
    setState(() => _isLoading = true);
    try {
      _registeredUsersCount = await _getRegisteredUsersCount();
      _likeCount = await EngagementsCollection().countEngagementsByType(
        eventID: widget.event.eventID,
        engagementType: 'like',
      );
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
            content: Text('Error fetching metrics: $e'),
            backgroundColor: Colors.red),
      );
    } finally {
      setState(() => _isLoading = false);
    }
  }

  Future<void> _fetchEventPerformanceReport() async {
    setState(() => _isLoading = true);
    try {
      _eventPerformanceReport = await FeedbackService()
          .getEventPerformanceReport(widget.event.eventID);
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
            content: Text('Error fetching report: $e'),
            backgroundColor: Colors.red),
      );
    } finally {
      setState(() => _isLoading = false);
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

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 3,
      child: Scaffold(
        appBar: AppBar(
          title: Text(widget.event.eventName, overflow: TextOverflow.ellipsis),
          bottom: TabBar(
            tabs: [
              Tab(text: 'Overview'),
              Tab(text: 'Engagement'),
              Tab(text: 'Feedback')
            ],
          ),
        ),
        body: _isLoading
            ? Center(child: CircularProgressIndicator())
            : TabBarView(
                children: [
                  _buildOverviewTab(),
                  _buildEngagementTab(),
                  _buildFeedbackTab(),
                ],
              ),
      ),
    );
  }

  Widget _buildOverviewTab() {
    final attendanceRate =
        (_eventPerformanceReport?['attendance_percentage'] as num?)
                ?.toDouble() ??
            0.0;
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        _buildAtAGlanceCard(
          label1: 'Registered',
          value1: _registeredUsersCount.toString(),
          label2: 'Attended',
          value2: widget.event.attendance.toString(),
          label3: 'Rate',
          value3: '${attendanceRate.toStringAsFixed(1)}%',
        ),
        const SizedBox(height: 16),
        _buildPieChartCard(
          title: 'Sentiment Distribution',
          sections: _makeSentimentSections(),
          legend: (_eventPerformanceReport?['sentiment_distribution']
                      as Map<String, dynamic>?)
                  ?.keys
                  .toList() ??
              [],
        ),
        const SizedBox(height: 16),
        _buildBarChartCard(
          title: 'Attendance vs Registered',
          groups: _makeAttendanceBars(),
          labels: ['Registered', 'Attended'],
        ),
      ],
    );
  }

  Widget _buildEngagementTab() {
    final likePercent = _registeredUsersCount > 0
        ? (_likeCount / _registeredUsersCount * 100.0)
        : 0.0;
    final ratingKeys = (_eventPerformanceReport?['rating_distribution']
                as Map<String, dynamic>?)
            ?.keys
            .toList() ??
        [];
    final ratingLabels = ratingKeys.map((k) => '$k★').toList();

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        _buildAtAGlanceCard(
          label1: 'Registered',
          value1: _registeredUsersCount.toString(),
          label2: 'Likes',
          value2: _likeCount.toString(),
          label3: 'Liked %',
          value3: '${likePercent.toStringAsFixed(1)}%',
        ),
        const SizedBox(height: 16),
        _buildBarChartCard(
          title: 'Rating Distribution',
          groups: _makeRatingBars(),
          labels: ratingLabels,
        ),
      ],
    );
  }

  Widget _buildFeedbackTab() {
    final keywords =
        (_eventPerformanceReport?['top_keywords'] as List<dynamic>?)
                ?.cast<String>() ??
            [];
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        if (keywords.isNotEmpty) ...[
          _buildBarChartCard(
            title: 'Keyword Mentions',
            groups: _makeKeywordBars(),
            labels: keywords,
            onTapLabel: (idx) => _showCommentsDialog(keywords[idx]),
          ),
          const SizedBox(height: 16),
        ],
        _buildChipsSection(keywords),
      ],
    );
  }

  Widget _buildAtAGlanceCard({
    required String label1,
    required String value1,
    required String label2,
    required String value2,
    required String label3,
    required String value3,
  }) {
    return Card(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      elevation: 2,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceAround,
          children: [
            _statItem(label1, value1),
            _statItem(label2, value2),
            _statItem(label3, value3),
          ],
        ),
      ),
    );
  }

  Widget _statItem(String label, String value) => Column(
        children: [
          Text(label, style: TextStyle(color: Colors.grey[600])),
          const SizedBox(height: 4),
          Text(value,
              style:
                  const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
        ],
      );

  Widget _buildPieChartCard({
    required String title,
    required List<PieChartSectionData> sections,
    List<String>? legend,
  }) {
    return Card(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: const TextStyle(fontWeight: FontWeight.bold)),
            const SizedBox(height: 12),
            SizedBox(
                height: 200,
                child: PieChart(PieChartData(
                    sections: sections,
                    centerSpaceRadius: 40,
                    sectionsSpace: 2))),
            if (legend != null && legend.isNotEmpty) ...[
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                children: List.generate(legend.length, (i) {
                  return Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                          width: 12, height: 12, color: sections[i].color),
                      const SizedBox(width: 4),
                      Text(legend[i]),
                    ],
                  );
                }),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildBarChartCard({
    required String title,
    required List<BarChartGroupData> groups,
    required List<String> labels,
    void Function(int)? onTapLabel,
  }) {
    return Card(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: const TextStyle(fontWeight: FontWeight.bold)),
            const SizedBox(height: 12),
            SizedBox(
              height: 200,
              child: BarChart(
                BarChartData(
                  barGroups: groups,
                  titlesData: FlTitlesData(
                    bottomTitles: AxisTitles(
                      sideTitles: SideTitles(
                        showTitles: true,
                        getTitlesWidget: (v, meta) {
                          final idx = v.toInt();
                          final label = idx < labels.length ? labels[idx] : '';
                          return GestureDetector(
                            onTap: () => onTapLabel?.call(idx),
                            child: Text(label,
                                style: const TextStyle(fontSize: 12)),
                          );
                        },
                      ),
                    ),
                    leftTitles: AxisTitles(
                        sideTitles:
                            SideTitles(showTitles: true, reservedSize: 40)),
                    topTitles:
                        AxisTitles(sideTitles: SideTitles(showTitles: false)),
                    rightTitles:
                        AxisTitles(sideTitles: SideTitles(showTitles: false)),
                  ),
                  gridData: FlGridData(show: false),
                  borderData: FlBorderData(show: false),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildChipsSection(List<String> keywords) {
    return Card(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Wrap(
          spacing: 8,
          children: keywords
              .map((k) => ActionChip(
                  label: Text(k), onPressed: () => _showCommentsDialog(k)))
              .toList(),
        ),
      ),
    );
  }

  void _showCommentsDialog(String keyword) {
    final comments = (_eventPerformanceReport?['keyword_feedback_map']
            as Map<String, dynamic>?)?[keyword] as List<dynamic>? ??
        [];
    showDialog(
      context: context,
      builder: (c) => AlertDialog(
        title: Text('Comments for "$keyword"'),
        content: SizedBox(
          width: double.maxFinite,
          height: 300,
          child: comments.isEmpty
              ? const Center(child: Text('No comments found.'))
              : ListView.builder(
                  itemCount: comments.length,
                  itemBuilder: (_, i) => ListTile(
                      dense: true,
                      title: Text(comments[i]['comment'] as String)),
                ),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Close'))
        ],
      ),
    );
  }

  // === Data builders (chart data) ===
  List<PieChartSectionData> _makeSentimentSections() {
    final sentimentDist = _eventPerformanceReport?['sentiment_distribution']
        as Map<String, dynamic>?;
    if (sentimentDist == null || sentimentDist.isEmpty) return [];
    final keys = sentimentDist.keys.toList();
    final values =
        sentimentDist.values.map((v) => (v as num).toDouble()).toList();
    final colors = [
      Colors.blue,
      Colors.green,
      Colors.orange,
      Colors.purple,
      Colors.red
    ];
    return List.generate(keys.length, (i) {
      return PieChartSectionData(
        value: values[i],
        color: colors[i % colors.length],
        title: '${keys[i]}\n${values[i].toStringAsFixed(1)}%',
        radius: 60,
        titleStyle: const TextStyle(fontSize: 12, color: Colors.white),
      );
    });
  }

  List<BarChartGroupData> _makeAttendanceBars() {
    final attendanceCounts =
        _eventPerformanceReport?['attendance_counts'] as Map<String, dynamic>?;
    if (attendanceCounts == null) return [];
    final registered =
        (attendanceCounts['registered'] as num?)?.toDouble() ?? 0.0;
    final attended = (attendanceCounts['attended'] as num?)?.toDouble() ?? 0.0;
    return [
      BarChartGroupData(x: 0, barRods: [
        BarChartRodData(toY: registered, width: 20, color: Colors.blue)
      ]),
      BarChartGroupData(x: 1, barRods: [
        BarChartRodData(toY: attended, width: 20, color: Colors.green)
      ]),
    ];
  }

  List<BarChartGroupData> _makeRatingBars() {
    final ratingDist = _eventPerformanceReport?['rating_distribution']
        as Map<String, dynamic>?;
    if (ratingDist == null || ratingDist.isEmpty) return [];
    final colors = [
      Colors.blue,
      Colors.green,
      Colors.orange,
      Colors.purple,
      Colors.red
    ];
    return ratingDist.entries.map((entry) {
      final star = int.tryParse(entry.key) ?? 1;
      final count = (entry.value as num).toDouble();
      return BarChartGroupData(
        x: star - 1,
        barRods: [
          BarChartRodData(
              toY: count, width: 15, color: colors[(star - 1) % colors.length])
        ],
      );
    }).toList();
  }

  List<BarChartGroupData> _makeKeywordBars() {
    final topKeywords =
        (_eventPerformanceReport?['top_keywords'] as List<dynamic>?)
                ?.cast<String>() ??
            [];
    final keywordMap = _eventPerformanceReport?['keyword_feedback_map']
        as Map<String, dynamic>?;
    if (topKeywords.isEmpty || keywordMap == null) return [];
    final colors = [
      Colors.blue,
      Colors.green,
      Colors.orange,
      Colors.purple,
      Colors.red
    ];
    return topKeywords.asMap().entries.map((entry) {
      final idx = entry.key;
      final kw = entry.value;
      final count =
          (keywordMap[kw] as List<dynamic>?)?.length.toDouble() ?? 0.0;
      return BarChartGroupData(
        x: idx,
        barRods: [
          BarChartRodData(
              toY: count, width: 20, color: colors[idx % colors.length])
        ],
      );
    }).toList();
  }
}
