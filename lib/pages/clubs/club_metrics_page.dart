import 'dart:io';
import 'dart:math' as math;

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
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
  String? _error;

  // Metrics
  Map<String, dynamic>? _clubHealthData;
  List<Map<String, dynamic>> _allFeedback = [];
  Map<String, dynamic>? _tagCloudData;
  int _totalLikes = 0;
  int _totalMembers = 0;
  List<Event> _events = [];

  // Report parameters
  String _reportType = 'Attendance';
  DateTimeRange? _dateRange;
  List<Map<String, dynamic>> _reportData = [];
  final ScrollController _scrollController = ScrollController();

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    _fetchClubMetrics();
  }

  Future<void> _fetchClubMetrics() async {
    setState(() => _isLoading = true);
    try {
      // Fetch club health
      _clubHealthData =
          await FeedbackService().getClubHealthReport(widget.clubId);

      // Fetch tag cloud
      _tagCloudData = await FeedbackService().getFeedbackTagCloud();

      // Fetch events
      final eventSnap = await FirebaseFirestore.instance
          .collection('events')
          .where('clubID', isEqualTo: widget.clubId)
          .get();
      _events = eventSnap.docs.map((d) => Event.fromFirestore(d)).toList();

      // Aggregate feedback and likes
      List<Map<String, dynamic>> feedbacks = [];
      int likes = 0;
      for (var e in _events) {
        feedbacks
            .addAll(await FeedbackService().getFeedbackForEvent(e.eventID));
        likes += await FeedbackService().countLikes(e.eventID);
      }

      // Member count
      final clubDoc = await FirebaseFirestore.instance
          .collection('clubs')
          .doc(widget.clubId)
          .get();
      _totalMembers = clubDoc.data()?['memberCount'] as int? ?? 0;

      setState(() {
        _allFeedback = feedbacks;
        _totalLikes = likes;
        _isLoading = false;
      });
    } catch (e) {
      setState(() {
        _isLoading = false;
        _error = 'Error: ${e.toString()}';
      });
    }
  }

  Future<void> _generateReport() async {
    if (_dateRange == null) {
      setState(() => _error = 'Please select a date range.');
      return;
    }
    setState(() {
      _isLoading = true;
      _error = null;
      _reportData = [];
    });
    try {
      final start = _dateRange!.start;
      final end = _dateRange!.end;

      if (_reportType == 'Attendance') {
        final snapshot = await FirebaseFirestore.instance
            .collection('events')
            .where('clubID', isEqualTo: widget.clubId)
            .where('eventDate', isGreaterThanOrEqualTo: start)
            .where('eventDate', isLessThanOrEqualTo: end)
            .get();

        if (snapshot.docs.isEmpty) {
          setState(() {
            _isLoading = false;
            _error = 'No events available for selected range.';
          });
          return;
        }

        _reportData = snapshot.docs.map((d) {
          final data = d.data();
          return {
            'Event': data['eventName'] ?? 'Unnamed Event',
            'Date': DateFormat('yyyy-MM-dd')
                .format((data['eventDate'] as Timestamp).toDate()),
            'Registrations': data['registrationLimit'] as int? ?? 0,
            'Attendance': data['attendance'] as int? ?? 0,
          };
        }).toList();
      } else if (_reportType == 'Feedback') {
        final snapshot = await FirebaseFirestore.instance
            .collection('events')
            .where('clubID', isEqualTo: widget.clubId)
            .where('eventDate', isGreaterThanOrEqualTo: start)
            .where('eventDate', isLessThanOrEqualTo: end)
            .get();

        if (snapshot.docs.isEmpty) {
          setState(() {
            _isLoading = false;
            _error = 'No events with feedback available for selected range.';
          });
          return;
        }

        List<Map<String, dynamic>> feedbackData = [];
        for (var doc in snapshot.docs) {
          final eventData = doc.data();
          final feedbackSnapshot = await FirebaseFirestore.instance
              .collection('events')
              .doc(doc.id)
              .collection('feedback')
              .get();

          for (var fb in feedbackSnapshot.docs) {
            final fbData = fb.data();
            feedbackData.add({
              'Event': eventData['eventName'] ?? 'Unnamed Event',
              'Date': DateFormat('yyyy-MM-dd')
                  .format((eventData['eventDate'] as Timestamp).toDate()),
              'Rating': fbData['rating'] as int? ?? 0,
              'Comment': fbData['comment'] as String? ?? '',
            });
          }
        }

        if (feedbackData.isEmpty) {
          setState(() {
            _isLoading = false;
            _error = 'No feedback available for selected range.';
          });
          return;
        }

        _reportData = feedbackData;
      }

      setState(() => _isLoading = false);
    } catch (e) {
      setState(() {
        _isLoading = false;
        _error = 'Error generating report: ${e.toString()}';
      });
    }
  }

  Widget _buildRegistrationVsAttendanceGraph() {
    if (_events.isEmpty) {
      return Card(
        elevation: 4,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        child: const Padding(
          padding: EdgeInsets.all(16),
          child: Text('No event data available for graph.'),
        ),
      );
    }

    // Prepare data for the graph
    final sortedEvents = _events
      ..sort((a, b) => a.eventDate.compareTo(b.eventDate));

    final spotsRegistered = <FlSpot>[];
    final spotsAttended = <FlSpot>[];
    final eventLabels = <String>[];

    for (int i = 0; i < sortedEvents.length; i++) {
      final event = sortedEvents[i];
      spotsRegistered
          .add(FlSpot(i.toDouble(), event.registrationLimit!.toDouble()));
      spotsAttended.add(FlSpot(i.toDouble(), event.attendance.toDouble()));
      eventLabels.add(event.eventName.length > 10
          ? '${event.eventName.substring(0, 10)}...'
          : event.eventName);
    }

    return Card(
      elevation: 4,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Registrations vs Attendance',
              style: Theme.of(context).textTheme.headlineSmall,
            ),
            const SizedBox(height: 16),
            SizedBox(
              height: 200,
              child: LineChart(
                LineChartData(
                  gridData: const FlGridData(show: true),
                  titlesData: FlTitlesData(
                    leftTitles: AxisTitles(
                      sideTitles: SideTitles(
                        showTitles: true,
                        reservedSize: 40,
                        getTitlesWidget: (value, meta) {
                          return Text(
                            value.toInt().toString(),
                            style: const TextStyle(fontSize: 12),
                          );
                        },
                      ),
                    ),
                    bottomTitles: AxisTitles(
                      sideTitles: SideTitles(
                        showTitles: true,
                        reservedSize: 60,
                        getTitlesWidget: (value, meta) {
                          final index = value.toInt();
                          if (index >= 0 && index < eventLabels.length) {
                            return SideTitleWidget(
                              axisSide: meta.axisSide,
                              child: Transform.rotate(
                                angle: -45 * 3.14159 / 180,
                                child: Text(
                                  eventLabels[index],
                                  style: const TextStyle(fontSize: 10),
                                ),
                              ),
                            );
                          }
                          return const Text('');
                        },
                      ),
                    ),
                    topTitles: const AxisTitles(
                        sideTitles: SideTitles(showTitles: false)),
                    rightTitles: const AxisTitles(
                        sideTitles: SideTitles(showTitles: false)),
                  ),
                  borderData: FlBorderData(show: true),
                  lineBarsData: [
                    LineChartBarData(
                      spots: spotsRegistered,
                      isCurved: true,
                      color: Colors.blue,
                      barWidth: 2,
                      dotData: const FlDotData(show: true),
                      belowBarData: BarAreaData(
                        show: true,
                        color: Colors.blue.withValues(alpha: 0.1),
                      ),
                    ),
                    LineChartBarData(
                      spots: spotsAttended,
                      isCurved: true,
                      color: Colors.green,
                      barWidth: 2,
                      dotData: const FlDotData(show: true),
                      belowBarData: BarAreaData(
                        show: true,
                        color: Colors.green.withValues(alpha: 0.1),
                      ),
                    ),
                  ],
                  minY: 0,
                  extraLinesData: ExtraLinesData(
                    horizontalLines: [
                      HorizontalLine(
                        y: 0,
                        color: Colors.grey.withOpacity(0.5),
                        strokeWidth: 1,
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: 12),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                _buildLegend(color: Colors.blue, text: 'Registrations'),
                const SizedBox(width: 16),
                _buildLegend(color: Colors.green, text: 'Attendance'),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildAttendanceTrackingGraph() {
    if (_events.isEmpty) {
      return Card(
        elevation: 4,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        child: const Padding(
          padding: EdgeInsets.all(16),
          child: Text('No event data available for graph.'),
        ),
      );
    }

    // Prepare data for the graph
    final sortedEvents = _events
      ..sort((a, b) => a.eventDate.compareTo(b.eventDate));

    final spots = <FlSpot>[];
    final dateLabels = <String>[];

    for (int i = 0; i < sortedEvents.length; i++) {
      final event = sortedEvents[i];
      spots.add(FlSpot(i.toDouble(), event.attendance.toDouble()));
      dateLabels.add(DateFormat('MM-dd').format(event.eventDate.toDate()));
    }

    return Card(
      elevation: 4,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Attendance Tracking',
              style: Theme.of(context).textTheme.headlineSmall,
            ),
            const SizedBox(height: 16),
            SizedBox(
              height: 200,
              child: LineChart(
                LineChartData(
                  gridData: const FlGridData(show: true),
                  titlesData: FlTitlesData(
                    leftTitles: AxisTitles(
                      sideTitles: SideTitles(
                        showTitles: true,
                        reservedSize: 40,
                        getTitlesWidget: (value, meta) {
                          return Text(
                            value.toInt().toString(),
                            style: const TextStyle(fontSize: 12),
                          );
                        },
                      ),
                    ),
                    bottomTitles: AxisTitles(
                      sideTitles: SideTitles(
                        showTitles: true,
                        reservedSize: 40,
                        getTitlesWidget: (value, meta) {
                          final index = value.toInt();
                          if (index >= 0 && index < dateLabels.length) {
                            return SideTitleWidget(
                              axisSide: meta.axisSide,
                              child: Text(
                                dateLabels[index],
                                style: const TextStyle(fontSize: 10),
                              ),
                            );
                          }
                          return const Text('');
                        },
                      ),
                    ),
                    topTitles: const AxisTitles(
                        sideTitles: SideTitles(showTitles: false)),
                    rightTitles: const AxisTitles(
                        sideTitles: SideTitles(showTitles: false)),
                  ),
                  borderData: FlBorderData(show: true),
                  lineBarsData: [
                    LineChartBarData(
                      spots: spots,
                      isCurved: true,
                      color: Colors.green,
                      barWidth: 2,
                      dotData: const FlDotData(show: true),
                      belowBarData: BarAreaData(
                        show: true,
                        color: Colors.green.withValues(alpha: 0.1),
                      ),
                    ),
                  ],
                  minY: 0,
                  extraLinesData: ExtraLinesData(
                    horizontalLines: [
                      HorizontalLine(
                        y: 0,
                        color: Colors.grey.withOpacity(0.5),
                        strokeWidth: 1,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

// Helper method for legend
  Widget _buildLegend({required Color color, required String text}) {
    return Row(
      children: [
        Container(
          width: 12,
          height: 12,
          color: color,
        ),
        const SizedBox(width: 4),
        Text(text, style: const TextStyle(fontSize: 12)),
      ],
    );
  }

  Future<void> _shareReport() async {
    if (_reportData.isEmpty) {
      setState(() => _error = 'Generate a report first.');
      return;
    }
    final csv = StringBuffer();
    csv.writeln('Event,Date,Registrations,Attendance');
    for (var row in _reportData) {
      csv.writeln(
          '${row['Event']},${row['Date']},${row['Registrations']},${row['Attendance']}');
    }
    final dir = await getTemporaryDirectory();
    final file =
        await File('${dir.path}/club_report.csv').writeAsString(csv.toString());
    await Share.shareXFiles([XFile(file.path)], text: 'Club Metrics Report');
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Club Metrics'),
        elevation: 0,
        backgroundColor: Theme.of(context).primaryColor,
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
          : RefreshIndicator(
              onRefresh: _fetchClubMetrics,
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(16.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (_error != null)
                      Container(
                        padding: const EdgeInsets.all(12),
                        margin: const EdgeInsets.only(bottom: 16),
                        decoration: BoxDecoration(
                          color: Colors.red[100],
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(_error!,
                            style: const TextStyle(color: Colors.red)),
                      ),
                    _buildMemberJoinChart(widget.clubId),
                    const SizedBox(height: 16),
                    _buildClubHealthSummary(),
                    const SizedBox(height: 16),
                    _buildFeedbackTagCloud(),
                    const SizedBox(height: 16),
                    _buildMembershipSection(),
                    const SizedBox(height: 16),
                    _buildEngagementSection(),
                    const SizedBox(height: 16),
                    _buildFeedbackSection(),
                    const Divider(height: 32),
                    _buildReportControls(),
                    const SizedBox(height: 16),
                    if (_reportData.isNotEmpty) _buildReportTable(),
                  ],
                ),
              ),
            ),
    );
  }

  /// Call this in your State to fetch and bucket join‐dates:
  Future<Map<DateTime, int>> _fetchCumulativeJoins(String clubId) async {
    final snap = await FirebaseFirestore.instance
        .collection('clubs')
        .doc(clubId)
        .collection('clubMembers')
        .orderBy('joinedAt')
        .get();

    // Count per day
    final Map<DateTime, int> daily = {};
    for (var doc in snap.docs) {
      final ts = doc.data()['joinedAt'] as Timestamp?;
      if (ts == null) continue;
      final d = DateTime(ts.toDate().year, ts.toDate().month, ts.toDate().day);
      daily[d] = (daily[d] ?? 0) + 1;
    }

    // Sort keys and build cumulative
    final dates = daily.keys.toList()..sort();
    final Map<DateTime, int> cumulative = {};
    int running = 0;
    for (final day in dates) {
      running += daily[day]!;
      cumulative[day] = running;
    }
    return cumulative;
  }

  /// The widget itself. Drops into your Column.
  Widget _buildMemberJoinChart(String clubId) {
    return Card(
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Members Joined Over Time',
                style: Theme.of(context).textTheme.headlineSmall),
            const SizedBox(height: 12),
            SizedBox(
              height: 220,
              child: FutureBuilder<Map<DateTime, int>>(
                future: _fetchCumulativeJoins(widget.clubId),
                builder: (ctx, snap) {
                  if (snap.connectionState != ConnectionState.done) {
                    return const Center(child: CircularProgressIndicator());
                  }

                  final data = snap.data;
                  if (data == null || data.isEmpty) {
                    return Center(
                      child: Text('No membership data yet.',
                          style: Theme.of(ctx).textTheme.bodyMedium),
                    );
                  }

                  final dataKeys = data.keys.toList()..sort();
                  final firstDate = dataKeys.first;
                  final lastDate = dataKeys.last;

                  // Fill all missing days
                  final fullData = <DateTime, int>{};
                  for (int i = 0;
                      i <= lastDate.difference(firstDate).inDays;
                      i++) {
                    final date = firstDate.add(Duration(days: i));
                    fullData[date] = data[date] ?? 0;
                  }

                  final dates = fullData.keys.toList();
                  final spots = <FlSpot>[];
                  final labels = <String>[];

                  for (int i = 0; i < dates.length; i++) {
                    spots.add(
                        FlSpot(i.toDouble(), fullData[dates[i]]!.toDouble()));
                    labels.add(DateFormat.Md().format(dates[i]));
                  }

                  final chartWidth = dates.length * 40.0;

                  // Auto-scroll to latest 30 days
                  WidgetsBinding.instance.addPostFrameCallback((_) {
                    final visibleWidth = MediaQuery.of(context).size.width - 60;
                    final scrollTo = chartWidth - visibleWidth;
                    if (_scrollController.hasClients && scrollTo > 0) {
                      _scrollController.jumpTo(scrollTo);
                    }
                  });

                  return Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // --- Fixed Y-axis chart (bottom aligned) ---
                      SizedBox(
                        width: 48,
                        child: Align(
                          alignment: Alignment.bottomCenter,
                          child: SizedBox(
                            height: 200,
                            child: LineChart(
                              LineChartData(
                                minY: 0,
                                maxY:
                                    spots.map((e) => e.y).reduce(math.max) + 1,
                                lineBarsData: [],
                                titlesData: FlTitlesData(
                                  leftTitles: AxisTitles(
                                    sideTitles: SideTitles(
                                      showTitles: true,
                                      reservedSize: 40,
                                      getTitlesWidget: (val, _) => Text(
                                        val.toInt().toString(),
                                        style: const TextStyle(fontSize: 10),
                                      ),
                                    ),
                                  ),
                                  topTitles: const AxisTitles(
                                      sideTitles:
                                          SideTitles(showTitles: false)),
                                  rightTitles: const AxisTitles(
                                      sideTitles:
                                          SideTitles(showTitles: false)),
                                  bottomTitles: const AxisTitles(
                                      sideTitles:
                                          SideTitles(showTitles: false)),
                                ),
                                borderData: FlBorderData(show: false),
                                gridData: FlGridData(show: false),
                              ),
                            ),
                          ),
                        ),
                      ),

                      const SizedBox(width: 8),

                      // --- Scrollable X-axis chart (no Scrollbar wrapper) ---
                      Expanded(
                        child: Align(
                          alignment: Alignment.bottomLeft,
                          child: SingleChildScrollView(
                            scrollDirection: Axis.horizontal,
                            controller: _scrollController,
                            child: SizedBox(
                              width: chartWidth < MediaQuery.of(ctx).size.width
                                  ? MediaQuery.of(ctx).size.width
                                  : chartWidth,
                              height: 200,
                              child: LineChart(
                                LineChartData(
                                  minY: 0,
                                  gridData: const FlGridData(show: true),
                                  borderData: FlBorderData(show: true),
                                  lineBarsData: [
                                    LineChartBarData(
                                      spots: spots,
                                      isCurved: true,
                                      barWidth: 2,
                                      dotData: const FlDotData(show: true),
                                      belowBarData: BarAreaData(
                                        show: true,
                                        color: Theme.of(ctx)
                                            .primaryColor
                                            .withOpacity(0.1),
                                      ),
                                      color: Theme.of(ctx).primaryColor,
                                    )
                                  ],
                                  titlesData: FlTitlesData(
                                    leftTitles: const AxisTitles(
                                        sideTitles:
                                            SideTitles(showTitles: false)),
                                    topTitles: const AxisTitles(
                                        sideTitles:
                                            SideTitles(showTitles: false)),
                                    rightTitles: const AxisTitles(
                                        sideTitles:
                                            SideTitles(showTitles: false)),
                                    bottomTitles: AxisTitles(
                                      sideTitles: SideTitles(
                                        showTitles: true,
                                        reservedSize: 60,
                                        getTitlesWidget: (v, meta) {
                                          final i = v.toInt();
                                          if (i < 0 || i >= labels.length)
                                            return const SizedBox();
                                          return SideTitleWidget(
                                            axisSide: meta.axisSide,
                                            child: Transform.rotate(
                                              angle: -45 * math.pi / 180,
                                              child: Text(labels[i],
                                                  style: const TextStyle(
                                                      fontSize: 10)),
                                            ),
                                          );
                                        },
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildClubHealthSummary() {
    final newM = _clubHealthData?['new_members_last_30_days'] ?? 0;
    final eventsH = _clubHealthData?['events_hosted_last_30_days'] ?? 0;
    final avgT = _clubHealthData?['average_turnout_percentage'] ?? 0.0;
    final taskC = _clubHealthData?['task_completion_rate'] ?? 0.0;
    final engagement = _clubHealthData?['member_engagement_score'] ?? 0.0;

    return Card(
      elevation: 4,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Club Health',
                style: Theme.of(context).textTheme.headlineSmall),
            const SizedBox(height: 12),
            _buildMetricRow(
                Icons.person_add, 'New Members (30d)', newM.toString()),
            _buildMetricRow(
                Icons.event, 'Events Hosted (30d)', eventsH.toString()),
            _buildMetricRow(
                Icons.percent, 'Avg Turnout', '${avgT.toStringAsFixed(1)}%'),
            _buildMetricRow(
                Icons.task, 'Task Completion', '${taskC.toStringAsFixed(1)}%'),
            _buildMetricRow(Icons.group, 'Engagement Score',
                '${engagement.toStringAsFixed(1)}%'),
          ],
        ),
      ),
    );
  }

  Widget _buildMetricRow(IconData icon, String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Icon(icon, color: Theme.of(context).primaryColor, size: 20),
          const SizedBox(width: 8),
          Expanded(child: Text(label)),
          Text(value, style: const TextStyle(fontWeight: FontWeight.bold)),
        ],
      ),
    );
  }

  Widget _buildFeedbackTagCloud() {
    final tags = _tagCloudData?['tags'] as List<dynamic>? ?? [];
    if (tags.isEmpty) {
      return Card(
        elevation: 4,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        child: const Padding(
          padding: EdgeInsets.all(16),
          child: Text('No tag cloud data available.'),
        ),
      );
    }

    return Card(
      elevation: 4,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Feedback Tag Cloud',
                style: Theme.of(context).textTheme.headlineSmall),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: tags.take(10).map((tag) {
                final word = tag['word'] as String;
                final count = tag['count'] as int;
                return Chip(
                  label: Text('$word ($count)'),
                  backgroundColor:
                      Theme.of(context).primaryColor.withValues(alpha: 0.1),
                  labelStyle: TextStyle(color: Theme.of(context).primaryColor),
                );
              }).toList(),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMembershipSection() {
    return Card(
      elevation: 4,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: ListTile(
        leading: const Icon(Icons.group, size: 32, color: Colors.blue),
        title: const Text('Total Members'),
        trailing: Text(
          '$_totalMembers',
          style: Theme.of(context).textTheme.headlineSmall,
        ),
      ),
    );
  }

  Widget _buildEngagementSection() {
    return Card(
      elevation: 4,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: ListTile(
        leading: const Icon(Icons.thumb_up, size: 32, color: Colors.green),
        title: const Text('Total Likes'),
        trailing: Text(
          '$_totalLikes',
          style: Theme.of(context).textTheme.headlineSmall,
        ),
      ),
    );
  }

  Widget _buildFeedbackSection() {
    if (_allFeedback.isEmpty) {
      return Card(
        elevation: 4,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        child: const Padding(
          padding: EdgeInsets.all(16),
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
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Feedback Analysis',
                style: Theme.of(context).textTheme.headlineSmall),
            const SizedBox(height: 12),
            _buildMetricRow(
                Icons.star, 'Avg Rating', '${avgRating.toStringAsFixed(1)}/5'),
            _buildMetricRow(
                Icons.flag, 'Flagged Comments', flaggedCount.toString()),
          ],
        ),
      ),
    );
  }

  Widget _buildReportControls() {
    return Card(
      elevation: 4,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Generate Report',
                style: Theme.of(context).textTheme.headlineSmall),
            const SizedBox(height: 12),
            // Use Column instead of Row to stack elements vertically
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                DropdownButtonFormField<String>(
                  decoration: InputDecoration(
                    border: const OutlineInputBorder(),
                    contentPadding:
                        const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    labelText: 'Report Type',
                    labelStyle:
                        TextStyle(color: Theme.of(context).primaryColor),
                  ),
                  value: _reportType,
                  onChanged: (v) => setState(() => _reportType = v!),
                  items: ['Attendance', 'Feedback']
                      .map((t) => DropdownMenuItem(value: t, child: Text(t)))
                      .toList(),
                  isExpanded: true,
                ),
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  onPressed: () async {
                    final dr = await showDateRangePicker(
                      context: context,
                      firstDate:
                          DateTime.now().subtract(const Duration(days: 365)),
                      lastDate: DateTime.now(),
                      builder: (context, child) {
                        return Theme(
                          data: Theme.of(context).copyWith(
                            colorScheme: ColorScheme.light(
                              primary: Theme.of(context).primaryColor,
                            ),
                          ),
                          child: child!,
                        );
                      },
                    );
                    if (dr != null) setState(() => _dateRange = dr);
                  },
                  icon: const Icon(Icons.date_range),
                  label: Text(
                    _dateRange == null
                        ? 'Select Date Range'
                        : '${DateFormat.yMd().format(_dateRange!.start)} - ${DateFormat.yMd().format(_dateRange!.end)}',
                    overflow: TextOverflow.ellipsis,
                  ),
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(double.infinity, 48),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            ElevatedButton(
              onPressed: _generateReport,
              style: ElevatedButton.styleFrom(
                minimumSize: const Size(double.infinity, 48),
              ),
              child: const Text('Generate Report'),
            ),
            const SizedBox(height: 8),
            if (_reportData.isNotEmpty)
              OutlinedButton.icon(
                onPressed: _shareReport,
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(double.infinity, 48),
                ),
                icon: const Icon(Icons.share),
                label: const Text('Share CSV'),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildReportTable() {
    final columns = _reportType == 'Attendance'
        ? ['Event', 'Date', 'Registrations', 'Attendance']
        : ['Event', 'Date', 'Rating', 'Comment'];

    return Card(
      elevation: 4,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: DataTable(
          columnSpacing: 16,
          columns: columns
              .map((c) => DataColumn(
                    label: Text(
                      c,
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                  ))
              .toList(),
          rows: _reportData.map((row) {
            return DataRow(
              cells: columns.map((c) {
                final value = row[c] ?? '';
                return DataCell(
                  c == 'Comment'
                      ? Text(
                          value.toString().length > 30
                              ? '${value.toString().substring(0, 30)}...'
                              : value.toString(),
                          overflow: TextOverflow.ellipsis,
                        )
                      : Text(value.toString()),
                );
              }).toList(),
            );
          }).toList(),
        ),
      ),
    );
  }
}
