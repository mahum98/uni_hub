import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';

class Task {
  final String assignedBy, description, eventId, status;
  final List<String> assignedTo;
  static const List<String> statuses = ['to do', 'in progress', 'completed'];

  Task(
      {required this.assignedBy,
      required this.description,
      required this.eventId,
      required this.status,
      required this.assignedTo})
      : assert(statuses.contains(status.toLowerCase()));
}

Map<String, dynamic> toMap(Task t) {
  return {
    'eventId': t.eventId,
    'description': t.description,
    'assignedBy': t.assignedBy,
    'assignedTo': t.assignedTo,
    'status': t.status,
  };
}

class TasksCollection {
  static final CollectionReference tasksRef =
      FirebaseFirestore.instance.collection('tasks');

  Stream<QuerySnapshot> getTasksByUser(String userId) {
    return tasksRef.where('assignedTo', arrayContains: userId).snapshots();
  }

  Stream<QuerySnapshot> getTasksByEvent(String eventId) {
    return tasksRef.where('eventId', isEqualTo: eventId).snapshots();
  }

  Future<List<DocumentSnapshot>> getEventsByIds(List<String> eventIds) async {
    final snaps = await FirebaseFirestore.instance
        .collection('events')
        .where(FieldPath.documentId, whereIn: eventIds)
        .get();
    return snaps.docs;
  }
}
