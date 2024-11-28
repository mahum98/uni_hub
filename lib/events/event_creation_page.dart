import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:uni_hub/clubs/club.dart';
import '../themes/custom_scaffold.dart';
import 'event.dart';

class EventCreationPage extends StatefulWidget {
  final String clubID; // Accept clubID as a parameter

  // Constructor to receive the clubID
  const EventCreationPage({Key? key, required this.clubID}) : super(key: key);

  @override
  _EventCreationPageState createState() => _EventCreationPageState();
}

class _EventCreationPageState extends State<EventCreationPage> {
  final _formKey = GlobalKey<FormState>();
  final EventCollection _eventCollection = EventCollection();
  String currentUserID = FirebaseAuth.instance.currentUser!.uid;

  // Form Fields
  String _description = '';
  String _eventName = '';
  String _eventType = '';
  bool _isPublic = false;
  String _location = '';
  DateTime _eventDate = DateTime.now();
  String _clubName = 'Fetching...';

  @override
  void initState() {
    super.initState();
    _fetchClubName();
  }
  Future<void> _fetchClubName() async {
    try {
      final clubsCollection = ClubsCollection();
      final clubData = await clubsCollection.getClubData(widget.clubID);

      if (clubData != null) {
        setState(() {
          _clubName = clubData['clubName'] ?? 'Unknown Club';
        });
      } else {
        setState(() {
          _clubName = 'Club not found';
        });
      }
    } catch (e) {
      print('Error in _fetchClubName: $e');
      setState(() {
        _clubName = 'Error fetching club name';
      });
    }
  }

  void _createEvent() async {
    if (_formKey.currentState?.validate() ?? false) {
      _formKey.currentState?.save();
      final event = Event(
        clubID: widget.clubID,
        description: _description,
        eventDate: Timestamp.fromDate(_eventDate),
        eventName: _eventName,
        eventType: _eventType,
        isPublic: _isPublic,
        location: _location,
        postedAt: Timestamp.now(),
        postedBy: currentUserID,
      );

      await _eventCollection.addEvent(event);

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Event "${event.eventName}" created successfully!')),
      );

      Navigator.pop(context);
    }
  }
  @override
  Widget build(BuildContext context) {
    return CustomScaffold(
      appBar: AppBar(
        title: const Text('Create New Event'),
      ),
      body: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Form(
          key: _formKey,
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Club Name (Read-only field)
                _buildReadOnlyField(
                  title: 'Club Name',
                  value: _clubName,
                ),
                // Event Name
                _buildLabeledField(
                  label: 'Event Name',
                  hintText: 'Enter event name',
                  validator: (value) {
                    if (value == null || value.isEmpty) {
                      return 'Please enter the event name';
                    }
                    return null;
                  },
                  onSaved: (value) => _eventName = value ?? '',
                ),
                // Event Type
                _buildLabeledField(
                  label: 'Event Type',
                  hintText: 'Specify the type of event',
                  onSaved: (value) => _eventType = value ?? '',
                ),
                // Description
                _buildLabeledField(
                  label: 'Description',
                  hintText: 'Enter event description',
                  maxLines: 3,
                  onSaved: (value) => _description = value ?? '',
                ),
                // Location
                _buildLabeledField(
                  label: 'Location',
                  hintText: 'Enter the event location',
                  validator: (value) {
                    if (value == null || value.isEmpty) {
                      return 'Please enter the location';
                    }
                    return null;
                  },
                  onSaved: (value) => _location = value ?? '',
                ),
                // Event Date
                _buildDatePickerField(
                  label: 'Event Date',
                  value: _eventDate,
                  onDatePicked: (pickedDate) {
                    setState(() {
                      _eventDate = pickedDate;
                    });
                  },
                ),
                // Public or Private
                SwitchListTile(
                  title: const Text('Is Public'),
                  value: _isPublic,
                  onChanged: (value) {
                    setState(() {
                      _isPublic = value;
                    });
                  },
                ),
                const SizedBox(height: 20),
                // Submit Button
                ElevatedButton(
                  onPressed: _createEvent,
                  style: ElevatedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 16.0),
                  ),
                  child: const Text(
                    'Create Event',
                    style: TextStyle(fontSize: 16),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildReadOnlyField({required String title, required String value}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold),
        ),
        Container(
          margin: const EdgeInsets.only(top: 8.0, bottom: 16.0),
          padding: const EdgeInsets.all(12.0),
          decoration: BoxDecoration(
            color: Colors.grey[200],
            borderRadius: BorderRadius.circular(8.0),
            border: Border.all(color: Colors.grey[400]!),
          ),
          child: Text(
            value,
            style: const TextStyle(fontSize: 16),
          ),
        ),
      ],
    );
  }

  Widget _buildLabeledField({
    required String label,
    String? hintText,
    int maxLines = 1,
    String? Function(String?)? validator,
    void Function(String?)? onSaved,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold),
        ),
        Container(
          margin: const EdgeInsets.only(top: 8.0, bottom: 10.0),
          padding: const EdgeInsets.all(4.0),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(8.0),
            border: Border.all(color: Colors.grey[400]!),
          ),
          child: TextFormField(
            decoration: InputDecoration(
              hintText: hintText,
              border: InputBorder.none,
            ),
            maxLines: maxLines,
            validator: validator,
            onSaved: onSaved,
          ),
        ),
      ],
    );
  }

  Widget _buildDatePickerField({
    required String label,
    required DateTime value,
    required void Function(DateTime) onDatePicked,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
        ),
        Container(
          margin: const EdgeInsets.only(top: 8.0, bottom: 16.0),
          padding: const EdgeInsets.all(12.0),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(8.0),
            border: Border.all(color: Colors.grey[400]!),
          ),
          child: InkWell(
            onTap: () async {
              DateTime? pickedDate = await showDatePicker(
                context: context,
                initialDate: value,
                firstDate: DateTime.now(),
                lastDate: DateTime(2100),
              );
              if (pickedDate != null) {
                onDatePicked(pickedDate);
              }
            },
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  '${value.toLocal()}'.split(' ')[0],
                  style: const TextStyle(fontSize: 16),
                ),
                const Icon(Icons.calendar_today, color: Colors.grey),
              ],
            ),
          ),
        ),
      ],
    );
  }
}