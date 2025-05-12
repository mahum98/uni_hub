import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:fluttertoast/fluttertoast.dart';
import 'package:intl/intl.dart';
import 'package:table_calendar/table_calendar.dart';
import 'package:uni_hub/components/club.dart';
import 'package:uni_hub/components/event.dart';

import '../events/event_page.dart';

class CalendarPage extends StatefulWidget {
  final String userID;

  CalendarPage({required this.userID});

  @override
  _CalendarPageState createState() => _CalendarPageState();
}

class _CalendarPageState extends State<CalendarPage> {
  DateTime _selectedDate = DateTime.now();
  List<Map<String, dynamic>> _personalEvents = [];
  List<Map<String, dynamic>> _semesterEvents = [];
  String? _currentSemester;

  @override
  void initState() {
    super.initState();
    _determineCurrentSemester();
    _fetchEventsForDate(_selectedDate);
  }

  void _determineCurrentSemester() {
    final now = DateTime.now();
    final month = now.month;
    _currentSemester =
        month >= 2 && month <= 6 ? 'spring${now.year}' : 'fall${now.year}';
  }

  Future<List<Map<String, dynamic>>> _fetchSemesterEventsForDate(
      DateTime date) async {
    try {
      final startOfDay = DateTime(date.year, date.month, date.day, 0, 0, 0);
      final endOfDay = DateTime(date.year, date.month, date.day, 23, 59, 00);

      final semesterSnapshot = await FirebaseFirestore.instance
          .collection('semester_calendar')
          .doc(_currentSemester)
          .get();

      final semesterEvents = <Map<String, dynamic>>[];

      if (semesterSnapshot.exists) {
        final data = semesterSnapshot.data()!;

        for (var key in ['examPeriods', 'holidays', 'officialEvents']) {
          final events = data[key] as List<dynamic>? ?? [];

          for (var raw in events) {
            final map = raw as Map<String, dynamic>;
            final dateStr = map['date']?.toString();
            if (dateStr == null || dateStr.isEmpty) continue;

            // parse start
            final start = DateTime.parse(dateStr);

            // parse end (optional)
            final endStr = map['endDate']?.toString();
            final end = endStr != null && endStr.isNotEmpty
                ? DateTime.parse(endStr)
                : start;

            // filter to match the requested date
            if (start.isAfter(endOfDay) || end.isBefore(startOfDay)) continue;

            semesterEvents.add({
              'id': '${semesterSnapshot.id}_${key}_${map['name']}',
              'title': map['name'] ?? '',
              'time': start.isBefore(end)
                  ? '${DateFormat('h:mm a').format(start)} - ${DateFormat('h:mm a').format(end)}'
                  : 'All Day',
              'eventId': semesterSnapshot.id,
              'type': 'semester',
            });
          }
        }
      }

      return semesterEvents;
    } catch (e) {
      debugPrint("Error fetching semester events: $e");
      Fluttertoast.showToast(msg: "Failed to fetch semester events.");
      return [];
    }
  }

  Future<void> _fetchEventsForDate(DateTime date) async {
    try {
      DateTime startOfDay = DateTime(date.year, date.month, date.day, 0, 0, 0);
      DateTime endOfDay = DateTime(date.year, date.month, date.day, 23, 59, 59);

      // Fetch personal events
      final personalSnapshot = await FirebaseFirestore.instance
          .collection('users')
          .doc(widget.userID)
          .collection('calendar')
          .where('eventDate',
              isGreaterThanOrEqualTo: Timestamp.fromDate(startOfDay))
          .where('eventDate', isLessThanOrEqualTo: Timestamp.fromDate(endOfDay))
          .get();

      // Fetch semester events
      final semesterEvents = await _fetchSemesterEventsForDate(date);

      setState(() {
        _personalEvents = personalSnapshot.docs.map((doc) {
          return {
            'id': doc.id,
            'title': doc['eventName'] ?? 'Unnamed Event',
            'time': doc['eventTime'] ?? 'All Day',
            'eventId': doc.id,
            'type': 'personal',
          };
        }).toList();

        _semesterEvents = semesterEvents;
      });
    } catch (e) {
      debugPrint("Error fetching events: $e");
      Fluttertoast.showToast(msg: "Failed to fetch events.");
      setState(() {
        _personalEvents = [];
        _semesterEvents = [];
      });
    }
  }

  void _onDaySelected(DateTime selectedDay, DateTime focusedDay) {
    setState(() {
      _selectedDate = selectedDay;
    });
    _fetchEventsForDate(selectedDay);
  }

  Future<void> _addEvent() async {
    final nameController = TextEditingController();
    final timeController = TextEditingController();

    await showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text("Add Event"),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: nameController,
                  decoration: const InputDecoration(labelText: "Event Name"),
                ),
                TextField(
                  controller: timeController,
                  decoration: const InputDecoration(
                    labelText: "Event Time (e.g., 02:00 PM - 04:00 PM)",
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text("Cancel"),
            ),
            ElevatedButton(
              onPressed: () async {
                final eventName = nameController.text.trim();
                final eventTime = timeController.text.trim();

                if (eventName.isEmpty) {
                  Fluttertoast.showToast(msg: "Event name cannot be empty.");
                  return;
                }

                try {
                  await FirebaseFirestore.instance
                      .collection('users')
                      .doc(widget.userID)
                      .collection('calendar')
                      .add({
                    'eventName': eventName,
                    'eventTime': eventTime.isEmpty ? "All Day" : eventTime,
                    'eventDate': Timestamp.fromDate(_selectedDate),
                  });

                  Navigator.pop(context);
                  _fetchEventsForDate(_selectedDate);
                  Fluttertoast.showToast(msg: "Event added successfully.");
                } catch (e) {
                  debugPrint("Error adding event: $e");
                  Fluttertoast.showToast(msg: "Failed to add event.");
                }
              },
              child: const Text("Add"),
            ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(
          "My Calendar",
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        /*actions: [
          IconButton(
            icon: const Icon(Icons.add),
            onPressed: _addEvent,
            color: Theme.of(context).colorScheme.onPrimary,
          ),
        ],*/
      ),
      body: Column(
        children: [
          TableCalendar(
            firstDay: DateTime.utc(2020, 1, 1),
            lastDay: DateTime.utc(2030, 12, 31),
            focusedDay: _selectedDate,
            selectedDayPredicate: (day) => isSameDay(_selectedDate, day),
            onDaySelected: _onDaySelected,
            calendarStyle: CalendarStyle(
              selectedDecoration: BoxDecoration(
                color: Theme.of(context).colorScheme.primary,
                shape: BoxShape.circle,
              ),
              todayDecoration: BoxDecoration(
                color: Colors.grey,
                shape: BoxShape.circle,
              ),
            ),
            headerStyle: const HeaderStyle(
              formatButtonVisible: false,
              titleCentered: true,
            ),
          ),
          const SizedBox(height: 16),
          Text(
            "Events for ${DateFormat('MMM d, yyyy').format(_selectedDate.toLocal())}",
            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
          ),
          Expanded(
            child: _personalEvents.isEmpty && _semesterEvents.isEmpty
                ? const Center(child: Text("No events for this date."))
                : ListView.builder(
                    itemCount: _personalEvents.length + _semesterEvents.length,
                    itemBuilder: (context, index) {
                      final event = index < _personalEvents.length
                          ? _personalEvents[index]
                          : _semesterEvents[index - _personalEvents.length];
                      final isSemesterEvent = index >= _personalEvents.length;

                      return Card(
                        color: isSemesterEvent
                            ? Colors.lightBlue[50]
                            : Theme.of(context).colorScheme.surface,
                        margin: const EdgeInsets.symmetric(
                            vertical: 8, horizontal: 16),
                        child: ListTile(
                          leading: CircleAvatar(
                            backgroundColor: isSemesterEvent
                                ? Colors.lightBlue
                                : Theme.of(context).colorScheme.primary,
                            child: Icon(
                              isSemesterEvent
                                  ? Icons.calendar_today
                                  : Icons.event,
                            ),
                          ),
                          title: Text(event['title']),
                          subtitle: Text(event['time']),
                          onTap: () async {
                            final e = await EventCollection()
                                .getEventById(event['eventId']);
                            if (e != null) {
                              final role = await ClubsCollection()
                                  .getUserRoleInClub(e.clubID, widget.userID);
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (context) => EventPage(
                                    isAdmin: role == 'admin',
                                    event: e,
                                  ),
                                ),
                              );
                            }
                          },
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}
