import 'package:cloud_firestore/cloud_firestore.dart';

class Report {
  final String reportId;
  final String reporterId;
  final String? reporterName;
  final String targetName; // Name of the target (e.g., username, club name, event name)
  final String targetType; // Type of target (e.g., "user", "club", "event")
  final String description;
  final DateTime timestamp;
  final String status; // Status of the report (e.g., "pending", "reviewed", "resolved", "rejected")
  final String? targetId; // Optional: Store the ID after mapping for internal use

  Report({
    required this.reportId,
    required this.reporterId,
    this.reporterName,
    required this.targetName,
    required this.targetType,
    required this.description,
    required this.timestamp,
    this.status = 'pending',
    this.targetId, // Optional field for internal use
  });

  /// Converts a Report instance to a Firestore-compatible map
  Map<String, dynamic> toFirestore() {
    return {
      'reportId': reportId,
      'reporterId': reporterId,
      'reporterName': reporterName,
      'targetName': targetName,
      'targetType': targetType,
      'description': description,
      'timestamp': Timestamp.fromDate(timestamp),
      'status': status,
      'targetId': targetId, // Optional, only if mapped
    };
  }

  /// Creates a Report instance from Firestore data
  factory Report.fromFirestore(Map<String, dynamic> data, String reportId) {
    return Report(
      reportId: reportId,
      reporterId: data['reporterId'] ?? '',
      reporterName: data['reporterName']?.toString(),
      targetName: data['targetName'] ?? '',
      targetType: data['targetType'] ?? '',
      description: data['description'] ?? '',
      timestamp: (data['timestamp'] as Timestamp).toDate(),
      status: data['status']?.toString() ?? 'pending',
      targetId: data['targetId']?.toString(), // Optional, only if stored
    );
  }
}

class ReportsCollection {
  final CollectionReference reportsCollection =
  FirebaseFirestore.instance.collection('reports');

  /// Finds a user, club, or event by name and returns its ID
  Future<String?> findTargetByName(String targetName, String targetType) async {
    try {
      CollectionReference collection;
      String fieldName;

      switch (targetType.toLowerCase()) {
        case 'user':
          collection = FirebaseFirestore.instance.collection('users');
          fieldName = 'username';
          break;
        case 'club':
          collection = FirebaseFirestore.instance.collection('clubs');
          fieldName = 'clubName';
          break;
        case 'event':
          collection = FirebaseFirestore.instance.collection('events');
          fieldName = 'eventName';
          break;
        default:
          throw Exception('Invalid target type');
      }

      final querySnapshot = await collection
          .where(fieldName, isEqualTo: targetName)
          .limit(1)
          .get();

      if (querySnapshot.docs.isNotEmpty) {
        return querySnapshot.docs.first.id;
      }
      return null; // Return null if no match is found
    } catch (e) {
      throw Exception("Failed to find target by name: $e");
    }
  }

  /// Creates a new report using the target name, mapping to ID internally
  Future<String> createReport({
    required String reporterId,
    String? reporterName,
    required String targetName,
    required String targetType,
    required String description,
  }) async {
    try {
      // Find the target ID by name
      final targetId = await findTargetByName(targetName, targetType);
      if (targetId == null) {
        throw Exception('Target not found with name: $targetName');
      }

      final docRef = await reportsCollection.add({
        'reporterId': reporterId,
        'reporterName': reporterName,
        'targetName': targetName,
        'targetType': targetType,
        'description': description,
        'timestamp': FieldValue.serverTimestamp(),
        'status': 'pending',
        'targetId': targetId, // Store the mapped ID for internal use
      });
      return docRef.id;
    } catch (e) {
      throw Exception("Failed to create report: $e");
    }
  }

  Stream<QuerySnapshot<Object?>> getUserReportsAsStream(String reporterId) {
    return reportsCollection
        .where('reporterId', isEqualTo: reporterId)
        .snapshots();
  }
  /// Fetches all reports (for App Managers)
  Stream<QuerySnapshot<Object?>> getAllReportsAsStream() {
    return reportsCollection
        .orderBy('timestamp', descending: true)
        .snapshots();
  }

  /// Updates a report's status or other fields
  Future<void> updateReport({
    required String reportId,
    String? status,
    String? managerResponse,
  }) async {
    try {
      final updateData = <String, dynamic>{};
      if (status != null) updateData['status'] = status;
      if (managerResponse != null) updateData['managerResponse'] = managerResponse;

      await reportsCollection.doc(reportId).update(updateData);
    } catch (e) {
      throw Exception("Failed to update report: $e");
    }
  }

  /// Deletes a report (optional, for App Managers or users)
  Future<void> deleteReport(String reportId) async {
    try {
      await reportsCollection.doc(reportId).delete();
    } catch (e) {
      throw Exception("Failed to delete report: $e");
    }
  }

  /// Fetches a specific report by ID
  Future<Report> getReport(String reportId) async {
    try {
      final doc = await reportsCollection.doc(reportId).get();
      if (!doc.exists) {
        throw Exception('Report not found');
      }
      return Report.fromFirestore(doc.data() as Map<String, dynamic>, doc.id);
    } catch (e) {
      throw Exception("Failed to fetch report: $e");
    }
  }
}