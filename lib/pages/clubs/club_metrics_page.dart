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

  // Initial metrics
  Map<String, dynamic>? _clubHealthData;
  Map<String, dynamic>? _memberEngagementData;
  List<Map<String, dynamic>> _allFeedback = [];
  int _totalLikes = 0;
  int _totalMembers = 0;
  List<Event> _events = [];

  // Report parameters
  String _reportType = 'Attendance';
  DateTimeRange? _dateRange;
  List<Map<String, dynamic>> _reportData = [];

  @override
  void initState() {
    super.initState();
    _fetchClubMetrics();
  }

  Future<void> _fetchClubMetrics() async {
    setState(() => _isLoading = true);
    try {
      // Fetch health and engagement
      _clubHealthData =
          await FeedbackService().getClubHealthReport(widget.clubId);
      _memberEngagementData =
          await FeedbackService().getMemberEngagementData(widget.clubId);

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
        _error = e.toString();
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

      final snapshot = await FirebaseFirestore.instance
          .collection('events')
          .where('clubID', isEqualTo: widget.clubId)
          .where('eventDate', isGreaterThanOrEqualTo: start)
          .where('eventDate', isLessThanOrEqualTo: end)
          .get();

      if (snapshot.docs.isEmpty) {
        setState(() {
          _isLoading = false;
        });
        setState(() => _error = 'No data available for selected range.');
        return;
      }

      _reportData = snapshot.docs.map((d) {
        final data = d.data();
        return {
          'Event': data['eventName'] ?? '',
          'Date': DateFormat('yyyy-MM-dd')
              .format((data['eventDate'] as Timestamp).toDate()),
          'Regs': (data['registeredUsers'] as List<dynamic>?)?.length ?? 0,
          'Attnd': data['attendedCount'] as int? ?? 0,
        };
      }).toList();

      setState(() => _isLoading = false);
    } catch (e) {
      setState(() {
        _isLoading = false;
        _error = e.toString();
      });
    }
  }

  Future<void> _shareReport() async {
    if (_reportData.isEmpty) {
      setState(() => _error = 'Generate a report first.');
      return;
    }
    final csv = StringBuffer();
    csv.writeln(_reportData.first.keys.join(','));
    for (var row in _reportData) {
      csv.writeln(row.values.join(','));
    }
    final dir = await getTemporaryDirectory();
    final xfile = XFile('${dir.path}/report.csv');
    Share.shareXFiles([xfile], text: 'Here is the report!');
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
          ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (_error != null)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: Text(_error!,
                          style: const TextStyle(color: Colors.red)),
                    ),
                  _buildClubHealthSummary(),
                  const SizedBox(height: 16),
                  _buildMemberEngagementSection(),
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
    );
  }

  Widget _buildClubHealthSummary() {
    final newM = _clubHealthData?['new_members_last_30_days'] ?? 0;
    final eventsH = _clubHealthData?['events_hosted_last_30_days'] ?? 0;
    final avgT = _clubHealthData?['average_turnout_percentage'] ?? 0.0;
    final taskC = _clubHealthData?['task_completion_rate'] ?? 0.0;
    return Card(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      elevation: 2,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Club Health', style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 8),
            Text('New Members (30d): $newM'),
            Text('Events Hosted (30d): $eventsH'),
            Text('Avg Turnout: ${avgT.toStringAsFixed(1)}%'),
            Text('Task Completion: ${taskC.toStringAsFixed(1)}%'),
          ],
        ),
      ),
    );
  }

  Widget _buildMemberEngagementSection() {
    final act =
        (_memberEngagementData?['active_members']?.length ?? 0).toDouble();
    final ina =
        (_memberEngagementData?['inactive_members']?.length ?? 0).toDouble();
    return Card(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      elevation: 2,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Member Engagement',
                style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 8),
            SizedBox(
              height: 180,
              child: PieChart(
                PieChartData(
                  sections: [
                    PieChartSectionData(
                        value: act,
                        color: Colors.green,
                        title: 'Active\n${act.toInt()}'),
                    PieChartSectionData(
                        value: ina,
                        color: Colors.red,
                        title: 'Inactive\n${ina.toInt()}'),
                  ],
                  centerSpaceRadius: 40,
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
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      elevation: 2,
      child: ListTile(
        leading: const Icon(Icons.group, size: 32, color: Colors.blue),
        title: Text('Total Members'),
        trailing: Text('$_totalMembers',
            style: Theme.of(context).textTheme.titleLarge),
      ),
    );
  }

  Widget _buildEngagementSection() {
    return Card(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      elevation: 2,
      child: ListTile(
        leading: const Icon(Icons.thumb_up, size: 32, color: Colors.green),
        title: Text('Total Likes'),
        trailing:
            Text('$_totalLikes', style: Theme.of(context).textTheme.titleLarge),
      ),
    );
  }

  Widget _buildFeedbackSection() {
    if (_allFeedback.isEmpty) {
      return const Card(
        child: Padding(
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
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      elevation: 2,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Feedback Analysis',
                style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 8),
            Text('Avg Rating: ${avgRating.toStringAsFixed(1)}/5'),
            Text('Flagged Comments: $flaggedCount'),
          ],
        ),
      ),
    );
  }

  Widget _buildReportControls() {
    return Card(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      elevation: 2,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Generate Report',
              style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 8),
          Row(children: [
            Expanded(
              child: DropdownButton<String>(
                isExpanded: true,
                value: _reportType,
                onChanged: (v) => setState(() => _reportType = v!),
                items: ['Attendance', 'Feedback']
                    .map((t) => DropdownMenuItem(value: t, child: Text(t)))
                    .toList(),
              ),
            ),
            const SizedBox(width: 12),
            ElevatedButton.icon(
              onPressed: () async {
                final dr = await showDateRangePicker(
                  context: context,
                  firstDate: DateTime.now().subtract(const Duration(days: 365)),
                  lastDate: DateTime.now(),
                );
                if (dr != null) setState(() => _dateRange = dr);
              },
              icon: const Icon(Icons.date_range),
              label: Text(_dateRange == null
                  ? 'Select Range'
                  : '${DateFormat.yMd().format(_dateRange!.start)} - ${DateFormat.yMd().format(_dateRange!.end)}'),
            ),
          ]),
          const SizedBox(height: 12),
          ElevatedButton(
              onPressed: _generateReport, child: const Text('Generate')),
          const SizedBox(height: 8),
          if (_reportData.isNotEmpty)
            ElevatedButton.icon(
              onPressed: _shareReport,
              icon: const Icon(Icons.share),
              label: const Text('Share CSV'),
            ),
        ]),
      ),
    );
  }

  Widget _buildReportTable() {
    final columns = _reportData.first.keys.toList();
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: DataTable(
        columns: columns.map((c) => DataColumn(label: Text(c))).toList(),
        rows: _reportData
            .map((row) => DataRow(
                  cells: columns
                      .map((c) => DataCell(Text(row[c].toString())))
                      .toList(),
                ))
            .toList(),
      ),
    );
  }
}
