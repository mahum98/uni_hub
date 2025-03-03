import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:intl/intl.dart';
import 'package:uni_hub/components/report.dart';

class ReportsPage extends StatefulWidget {
  final String userId;

  const ReportsPage({required this.userId, Key? key}) : super(key: key);

  @override
  State<ReportsPage> createState() => _ReportsPageState();
}

class _ReportsPageState extends State<ReportsPage> {
  final TextEditingController _targetNameController = TextEditingController();
  final TextEditingController _descriptionController = TextEditingController();
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  final ReportsCollection reportsCollection = ReportsCollection();
  String _targetType = 'user';

  Future<void> submitReport() async {
    if (!_formKey.currentState!.validate()) return;
    try {
      final reporterName = (await FirebaseFirestore.instance
              .collection('users')
              .doc(widget.userId)
              .get())
          .data()?['username'];
      await reportsCollection.createReport(
        reporterId: widget.userId,
        reporterName: reporterName,
        targetName: _targetNameController.text.trim(),
        targetType: _targetType.toLowerCase(),
        description: _descriptionController.text.trim(),
      );
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Report submitted successfully')),
      );
      Navigator.pop(context);
      _targetNameController.clear();
      _descriptionController.clear();
      _targetType = 'user';
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error submitting report: $e')),
      );
    }
  }

  void _showReportDialog() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Submit New Report',
            style: Theme.of(context).textTheme.headlineSmall),
        content: SingleChildScrollView(
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TextFormField(
                  controller: _targetNameController,
                  decoration: InputDecoration(
                    labelText: 'Target Name',
                    border: OutlineInputBorder(),
                  ),
                  validator: (value) =>
                      value == null || value.isEmpty ? 'Required' : null,
                ),
                SizedBox(height: 16),
                Text('Target Type',
                    style: Theme.of(context).textTheme.bodyMedium),
                Wrap(
                  children: ['user', 'club', 'event'].map((type) {
                    return Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Radio<String>(
                          value: type,
                          groupValue: _targetType,
                          onChanged: (value) => setState(() {
                            _targetType = value!;
                          }),
                        ),
                        Text(type,
                            style: Theme.of(context).textTheme.bodyMedium),
                      ],
                    );
                  }).toList(),
                ),
                SizedBox(height: 16),
                TextFormField(
                  controller: _descriptionController,
                  decoration: InputDecoration(
                    labelText: 'Description',
                    border: OutlineInputBorder(),
                  ),
                  maxLines: 5,
                  validator: (value) =>
                      value == null || value.isEmpty ? 'Required' : null,
                ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context), child: Text('Cancel')),
          ElevatedButton(onPressed: submitReport, child: Text('Submit')),
        ],
      ),
    );
  }

  Future<void> _confirmDelete(String reportId) async {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Delete Report'),
        content: Text('Are you sure you want to delete this report?'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context), child: Text('Cancel')),
          TextButton(
            onPressed: () async {
              await reportsCollection.deleteReport(reportId);
              Navigator.pop(context);
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(content: Text('Report deleted successfully')),
              );
            },
            child: Text('Delete', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final screenWidth = MediaQuery.of(context).size.width;

    return Scaffold(
      appBar: AppBar(title: Text('My Reports')),
      body: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('My Submitted Reports',
                style: Theme.of(context).textTheme.headlineSmall),
            SizedBox(height: 8),
            Expanded(
              child: StreamBuilder<QuerySnapshot>(
                stream: reportsCollection.getUserReportsAsStream(widget.userId),
                builder: (context, snapshot) {
                  if (snapshot.connectionState == ConnectionState.waiting) {
                    return Center(child: CircularProgressIndicator());
                  }
                  if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
                    return Center(child: Text('No reports found.'));
                  }

                  final reports = snapshot.data!.docs;
                  final sortedReports = reports.toList()
                    ..sort((a, b) => (b['timestamp'] as Timestamp)
                        .compareTo(a['timestamp'] as Timestamp));

                  return SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: DataTable(
                      columnSpacing: screenWidth * 0.05,
                      columns: [
                        DataColumn(label: Text('Target')),
                        DataColumn(label: Text('Description')),
                        DataColumn(label: Text('Status')),
                        DataColumn(label: Text('Submitted')),
                      ],
                      rows: sortedReports.map((report) {
                        final data = report.data() as Map<String, dynamic>;
                        final timestamp =
                            (data['timestamp'] as Timestamp).toDate();
                        final status = data['status'] ?? 'pending';
                        return DataRow(
                          cells: [
                            DataCell(
                              GestureDetector(
                                onLongPress: () {
                                  showMenu(
                                    context: context,
                                    position:
                                        RelativeRect.fromLTRB(100, 100, 0, 0),
                                    items: [
                                      PopupMenuItem(
                                        child: Text('Delete'),
                                        onTap: () => _confirmDelete(report.id),
                                      ),
                                    ],
                                  );
                                },
                                child: Text(
                                    '${data['targetName']} (${data['targetType']})'),
                              ),
                            ),
                            DataCell(Text(data['description'] ?? 'N/A')),
                            DataCell(Text(status)),
                            DataCell(Text(DateFormat('yyyy-MM-dd HH:mm')
                                .format(timestamp))),
                          ],
                        );
                      }).toList(),
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
      // floatingActionButton: FloatingActionButton(
      // onPressed: _showReportDialog,
      // child: Icon(Icons.add, color: Colors.white),
      // backgroundColor: Theme.of(context).colorScheme.primary,
      // ),
    );
  }
}
