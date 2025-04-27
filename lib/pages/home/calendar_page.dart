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
  List<Map<String, dynamic>> _events = [];

  Future<void> _fetchEventsForDate(DateTime date) async {
    try {
      DateTime startOfDay = DateTime(date.year, date.month, date.day, 0, 0, 0);
      DateTime endOfDay = DateTime(date.year, date.month, date.day, 23, 59, 59);

      final snapshot = await FirebaseFirestore.instance
          .collection('users')
          .doc(widget.userID)
          .collection('calendar')
          .where('eventDate',
              isGreaterThanOrEqualTo: Timestamp.fromDate(startOfDay))
          .where('eventDate', isLessThanOrEqualTo: Timestamp.fromDate(endOfDay))
          .get();

      setState(() {
        _events = snapshot.docs.map((doc) {
          return {
            'id': doc.id,
            'title': doc['eventName'] ?? 'Unnamed Event',
            'time': doc['eventTime'] ?? 'All Day',
            'eventId': doc.id, // Add eventId for future use
          };
        }).toList();
      });
    } catch (e) {
      print("Error fetching events: $e");
      Fluttertoast.showToast(msg: "Failed to fetch events.");
      setState(() {
        _events = [];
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
          title: Text("Add Event"),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: nameController,
                  decoration: InputDecoration(labelText: "Event Name"),
                ),
                TextField(
                  controller: timeController,
                  decoration: InputDecoration(
                    labelText: "Event Time (e.g., 02:00 PM - 04:00 PM)",
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text("Cancel"),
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
                  print("Error adding event: $e");
                  Fluttertoast.showToast(msg: "Failed to add event.");
                }
              },
              child: Text("Add"),
            ),
          ],
        );
      },
    );
  }

  @override
  void initState() {
    super.initState();
    _fetchEventsForDate(_selectedDate);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(
          "My Calendar",
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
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
            headerStyle: HeaderStyle(
              formatButtonVisible: false,
              titleCentered: true,
            ),
          ),
          SizedBox(height: 16),
          Text(
            "Events for ${DateFormat('MMM d, yyyy').format(_selectedDate.toLocal())}",
            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
          ),
          Expanded(
            child: _events.isEmpty
                ? Center(child: Text("No events for this date."))
                : ListView.builder(
                    itemCount: _events.length,
                    itemBuilder: (context, index) {
                      final event = _events[index];
                      return Card(
                        color: Theme.of(context).colorScheme.surface,
                        margin:
                            EdgeInsets.symmetric(vertical: 8, horizontal: 16),
                        child: ListTile(
                          leading: CircleAvatar(
                            backgroundColor:
                                Theme.of(context).colorScheme.primary,
                            child: Icon(Icons.event),
                          ),
                          title: Text(event['title']),
                          subtitle: Text(event['time']),
                          onTap: () async {
                            final e = await EventCollection()
                                .getEventById(event['id']);
                            final role = await ClubsCollection()
                                .getUserRoleInClub(e!.clubID, widget.userID);
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (context) => EventPage(
                                    isAdmin: role == 'admin', event: e),
                              ),
                            );
                          },
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
      // floatingActionButton: FloatingActionButton(
      //   onPressed: _addEvent,
      //   child: Icon(Icons.add),
      //   backgroundColor: Theme.of(context).colorScheme.primary,
      // ),
    );
  }
}
