import 'dart:math' as math;

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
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
  bool _isChartLoading = true;
  Map<String, dynamic>? _eventPerformanceReport;
  int _registeredUsersCount = 0;
  int _likeCount = 0;
  int _shareCount = 0;
  List<Map<String, dynamic>> _likes = [];
  List<Map<String, dynamic>> _shares = [];
  List<FlSpot> _likeSpots = [];
  List<FlSpot> _shareSpots = [];

  @override
  void initState() {
    super.initState();
    _fetchMetrics();
    _fetchEventPerformanceReport();
  }

  Future<void> _fetchMetrics() async {
    setState(() {
      _isLoading = true;
      _isChartLoading = true;
    });
    try {
      _registeredUsersCount = await _getRegisteredUsersCount();
      _likeCount = await EngagementsCollection().countEngagementsByType(
        eventID: widget.event.eventID,
        engagementType: 'like',
      );
      _likes = await _fetchEngagements('like');
      _shares = await _fetchEngagements('share');
      _shareCount = _shares.length;
      _likeSpots = _buildCumulativeSpots(_likes);
      _shareSpots = _buildCumulativeSpots(_shares);
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Error fetching metrics: $e'),
          backgroundColor: Colors.red,
        ),
      );
    } finally {
      setState(() {
        _isLoading = false;
        _isChartLoading = false;
      });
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
          backgroundColor: Colors.red,
        ),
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

  Future<List<Map<String, dynamic>>> _fetchEngagements(String type) async {
    final snapshot = await FirebaseFirestore.instance
        .collection('events')
        .doc(widget.event.eventID)
        .collection('engagements')
        .where('type', isEqualTo: type)
        .orderBy('timestamp', descending: false)
        .get();
    return snapshot.docs.map((doc) {
      final data = doc.data();
      data['timestamp'] =
          (data['timestamp'] as Timestamp?)?.toDate() ?? DateTime.now();
      return data;
    }).toList();
  }

  List<FlSpot> _buildCumulativeSpots(List<Map<String, dynamic>> engagements) {
    if (engagements.isEmpty) return [];
    engagements.sort((a, b) =>
        (a['timestamp'] as DateTime).compareTo(b['timestamp'] as DateTime));
    List<FlSpot> spots = [];
    int cumulative = 0;
    for (var eng in engagements) {
      cumulative++;
      final x =
          (eng['timestamp'] as DateTime).millisecondsSinceEpoch.toDouble();
      spots.add(FlSpot(x, cumulative.toDouble()));
    }
    return spots;
  }

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 3,
      child: Scaffold(
        appBar: AppBar(
          title: Text(widget.event.eventName, overflow: TextOverflow.ellipsis),
          bottom: TabBar(
            indicatorColor: Theme.of(context).primaryColor,
            labelColor: Theme.of(context).primaryColor,
            unselectedLabelColor: Colors.grey,
            tabs: const [
              Tab(text: 'Overview'),
              Tab(text: 'Engagement'),
              Tab(text: 'Feedback'),
            ],
          ),
        ),
        body: Stack(
          children: [
            TabBarView(
              children: [
                _buildOverviewTab(),
                _buildEngagementTab(),
                _buildFeedbackTab(),
              ],
            ),
            if (_isLoading)
              const LinearProgressIndicator(
                backgroundColor: Colors.grey,
                valueColor: AlwaysStoppedAnimation<Color>(Colors.blue),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildOverviewTab() {
    if (_eventPerformanceReport == null && !_isLoading) {
      return const Center(
          child: Text('No performance data available for this event.',
              style: TextStyle(fontSize: 16)));
    }
    final attendanceRate = _registeredUsersCount > 0
        ? (widget.event.attendance / _registeredUsersCount * 100.0)
        : 0.0;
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
    if (_eventPerformanceReport == null && !_isLoading) {
      return const Center(
          child: Text('No engagement data available for this event.',
              style: TextStyle(fontSize: 16)));
    }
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
          label1: 'Likes',
          value1: _likeCount.toString(),
          label2: 'Shares',
          value2: _shareCount.toString(),
          label3: 'Liked %',
          value3: '${likePercent.toStringAsFixed(1)}%',
        ),
        const SizedBox(height: 16),
        _buildBarChartCard(
          title: 'Rating Distribution',
          groups: _makeRatingBars(),
          labels: ratingLabels,
        ),
        const SizedBox(height: 16),
        _buildLineChartCard(
          title: 'Likes and Shares Over Time',
          likeSpots: _likeSpots,
          shareSpots: _shareSpots,
        ),
      ],
    );
  }

  Widget _buildFeedbackTab() {
    final keywords =
        (_eventPerformanceReport?['top_keywords'] as List<dynamic>?)
                ?.cast<String>() ??
            [];
    if (keywords.isEmpty && !_isLoading) {
      return const Center(
          child: Text('No feedback data available for this event.',
              style: TextStyle(fontSize: 16)));
    }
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
      elevation: 4,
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
          Text(label, style: TextStyle(color: Colors.grey[600], fontSize: 14)),
          const SizedBox(height: 4),
          Text(
            value,
            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
          ),
        ],
      );

  Widget _buildPieChartCard({
    required String title,
    required List<PieChartSectionData> sections,
    List<String>? legend,
  }) {
    if (sections.isEmpty && !_isLoading) {
      return const Card(
        child: Padding(
          padding: EdgeInsets.all(16),
          child: Text('No sentiment data available.',
              style: TextStyle(fontSize: 14)),
        ),
      );
    }
    return Card(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      elevation: 4,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title,
                style:
                    const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
            const SizedBox(height: 12),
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
    if (groups.isEmpty && !_isLoading) {
      return Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Text('No $title data available.',
              style: const TextStyle(fontSize: 14)),
        ),
      );
    }
    return Card(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      elevation: 4,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title,
                style:
                    const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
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

  Widget _buildLineChartCard({
    required String title,
    required List<FlSpot> likeSpots,
    required List<FlSpot> shareSpots,
  }) {
    final hasData = likeSpots.isNotEmpty || shareSpots.isNotEmpty;

    return Card(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      elevation: 4,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title,
                style:
                    const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
            const SizedBox(height: 12),

            // Animate between loading / empty / chart
            AnimatedSwitcher(
              duration: const Duration(milliseconds: 300),
              child: _isChartLoading
                  // 1) Loading skeleton
                  ? Container(
                      key: const ValueKey('loading'),
                      height: 200,
                      color: Colors.grey.shade300,
                    )
                  : !hasData
                      // 2) Empty state
                      ? Container(
                          key: const ValueKey('empty'),
                          height: 200,
                          alignment: Alignment.center,
                          child: Text(
                            'No likes or shares yet.',
                            style: TextStyle(color: Colors.grey[600]),
                          ),
                        )
                      // 3) Actual chart
                      : SizedBox(
                          key: const ValueKey('chart'),
                          height: 200,
                          child: LineChart(
                            LineChartData(
                              minX: likeSpots.fold<double>(
                                  double.infinity, (m, e) => e.x < m ? e.x : m),
                              maxX: likeSpots.fold<double>(
                                  double.negativeInfinity,
                                  (m, e) => e.x > m ? e.x : m),
                              minY: 0,
                              maxY: ([
                                    ...likeSpots.map((s) => s.y),
                                    ...shareSpots.map((s) => s.y)
                                  ].fold<double>(0, (p, y) => y > p ? y : p)) +
                                  1,
                              gridData: FlGridData(
                                  show: true, drawVerticalLine: false),
                              borderData: FlBorderData(
                                show: true,
                                border: Border.all(color: Colors.grey.shade300),
                              ),
                              lineBarsData: [
                                if (likeSpots.isNotEmpty)
                                  LineChartBarData(
                                    spots: likeSpots,
                                    isCurved: true,
                                    color: Colors.blue,
                                    barWidth: 2,
                                    dotData: FlDotData(show: false),
                                  ),
                                if (shareSpots.isNotEmpty)
                                  LineChartBarData(
                                    spots: shareSpots,
                                    isCurved: true,
                                    color: Colors.green,
                                    barWidth: 2,
                                    dotData: FlDotData(show: false),
                                  ),
                              ],
                              titlesData: FlTitlesData(
                                bottomTitles: AxisTitles(
                                  sideTitles: SideTitles(
                                    showTitles: true,
                                    getTitlesWidget: (value, meta) {
                                      final date =
                                          DateTime.fromMillisecondsSinceEpoch(
                                              value.toInt());
                                      return Transform.rotate(
                                        angle: -45 * math.pi / 180,
                                        child: Text(
                                          DateFormat.Md().format(date),
                                          style: const TextStyle(fontSize: 10),
                                        ),
                                      );
                                    },
                                  ),
                                ),
                                leftTitles: AxisTitles(
                                  sideTitles: SideTitles(
                                    showTitles: true,
                                    reservedSize: 40,
                                    getTitlesWidget: (v, meta) => Text(
                                      v.toInt().toString(),
                                      style: const TextStyle(fontSize: 12),
                                    ),
                                  ),
                                ),
                                topTitles: const AxisTitles(
                                    sideTitles: SideTitles(showTitles: false)),
                                rightTitles: const AxisTitles(
                                    sideTitles: SideTitles(showTitles: false)),
                              ),
                            ),
                          ),
                        ),
            ),

            // Legend
            if (!_isChartLoading && hasData) ...[
              const SizedBox(height: 12),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  if (likeSpots.isNotEmpty) ...[
                    _legendDot(Colors.blue),
                    const SizedBox(width: 4),
                    const Text('Likes'),
                    const SizedBox(width: 16),
                  ],
                  if (shareSpots.isNotEmpty) ...[
                    _legendDot(Colors.green),
                    const SizedBox(width: 4),
                    const Text('Shares'),
                  ],
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _legendDot(Color c) => Container(
        width: 12,
        height: 12,
        decoration: BoxDecoration(color: c, shape: BoxShape.circle),
      );

  Widget _buildChipsSection(List<String> keywords) {
    if (keywords.isEmpty && !_isLoading) {
      return const Card(
        child: Padding(
          padding: EdgeInsets.all(16),
          child: Text('No keywords found.', style: TextStyle(fontSize: 14)),
        ),
      );
    }
    return Card(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      elevation: 4,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Wrap(
          spacing: 8,
          children: keywords
              .map((k) => ActionChip(
                    label: Text(k),
                    onPressed: () => _showCommentsDialog(k),
                    backgroundColor:
                        Theme.of(context).primaryColor.withOpacity(0.1),
                  ))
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
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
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
                    title: Text(comments[i]['comment'] as String),
                  ),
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
    final attended = widget.event.attendance.toDouble();
    final registered = _registeredUsersCount.toDouble();
    if (registered == 0 && attended == 0) return [];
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
