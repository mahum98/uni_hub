import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:intl/intl.dart';
import '../themes/custom_scaffold.dart';
import '../clubs/club.dart';
import '../events/event.dart';

class EventCreationPage extends StatefulWidget {
  final String clubID;

  const EventCreationPage({Key? key, required this.clubID}) : super(key: key);

  @override
  _EventCreationPageState createState() => _EventCreationPageState();
}

class _EventCreationPageState extends State<EventCreationPage> {
  final _formKey = GlobalKey<FormState>();
  final EventCollection _eventCollection = EventCollection();

  // Form Fields
  String _eventName = '';
  String _eventType = '';
  String _description = '';
  String _location = '';
  bool _isPublic = false;
  DateTime _eventDate = DateTime.now();
  TimeOfDay? _startTime;
  TimeOfDay? _endTime;
  bool _isAllDay = false;
  String? _googleFormLink;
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

      setState(() {
        _clubName = clubData?['clubName'] ?? 'Unknown Club';
      });
    } catch (e) {
      print('Error fetching club name: $e');
      setState(() {
        _clubName = 'Error fetching club name';
      });
    }
  }

  Future<void> _pickDate() async {
    DateTime? pickedDate = await showDatePicker(
      context: context,
      initialDate: _eventDate,
      firstDate: DateTime.now(),
      lastDate: DateTime(2100),
    );

    if (pickedDate != null) {
      setState(() {
        _eventDate = pickedDate;
      });
    }
  }

  Future<void> _pickTime(bool isStartTime) async {
    TimeOfDay? pickedTime = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.now(),
    );

    if (pickedTime != null) {
      setState(() {
        if (isStartTime) {
          _startTime = pickedTime;
        } else {
          _endTime = pickedTime;
        }
      });
    }
  }Future<void> _createEvent() async {
    if (!(_formKey.currentState?.validate() ?? false)) {
      return; // Stop execution if form validation fails
    }

    // Save the form state
    _formKey.currentState?.save();

    // Time validation and formatting
    String? timeFrame;
    if (_isAllDay) {
      timeFrame = 'All Day';
    } else {
      if (_startTime == null || _endTime == null) {
        _showSnackbar('Please select both start and end times.');
        return;
      }
      if (_endTime!.hour < _startTime!.hour ||
          (_endTime!.hour == _startTime!.hour && _endTime!.minute <= _startTime!.minute)) {
        _showSnackbar('End time must be after start time.');
        return;
      }
      timeFrame = '${_startTime!.format(context)} - ${_endTime!.format(context)}';
    }

    String eventID = FirebaseFirestore.instance.collection('events').doc().id;

    // Create the Event object
    final event = Event(
      eventID: eventID,
      clubID: widget.clubID,
      eventName: _eventName,
      eventType: _eventType,
      description: _description,
      location: _location,
      eventDate: Timestamp.fromDate(_eventDate),
      eventTimeFrame: timeFrame,
      isPublic: _isPublic,
      postedBy: FirebaseAuth.instance.currentUser!.uid,
      postedAt: Timestamp.now(),
      googleFormLink: _googleFormLink,
      happened: false
    );

    try {
      // Save event to Firestore
      await _eventCollection.addEvent(event);
      _showSnackbar('Event "${event.eventName}" created successfully!');
      Navigator.pop(context, true); // Navigate back with success status
    } catch (e) {
      _showSnackbar('Failed to create event: ${e.toString()}');
    }
  }

// Utility method for showing a Snackbar
  void _showSnackbar(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }


  @override
  Widget build(BuildContext context) {
    return CustomScaffold(
      appBar: AppBar(
        title: const Text('Create New Event'),
      ),
      body: SingleChildScrollView(
        child: Padding(
          padding: const EdgeInsets.all(16.0),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Create Event for $_clubName',
                  style: Theme.of(context).textTheme.headlineMedium,
                ),
                const SizedBox(height: 20),
                _buildTextField(
                  label: 'Event Name',
                  hint: 'Enter event name',
                  validator: (value) =>
                  value == null || value.isEmpty ? 'Event name is required' : null,
                  onSaved: (value) => _eventName = value ?? '',
                ),
                const SizedBox(height: 16),
                _buildTextField(
                  label: 'Event Type',
                  hint: 'Enter event type (e.g., Workshop)',
                  onSaved: (value) => _eventType = value ?? '',
                ),
                const SizedBox(height: 16),
                _buildTextField(
                  label: 'Description',
                  hint: 'Enter event description',
                  maxLines: 3,
                  onSaved: (value) => _description = value ?? '',
                ),
                const SizedBox(height: 16),
                _buildTextField(
                  label: 'Location',
                  hint: 'Enter event location',
                  validator: (value) =>
                  value == null || value.isEmpty ? 'Location is required' : null,
                  onSaved: (value) => _location = value ?? '',
                ),
                const SizedBox(height: 16),
                GestureDetector(
                  onTap: _pickDate,
                  child: _buildReadOnlyField(
                    label: 'Event Date',
                    value: DateFormat('yyyy-MM-dd').format(_eventDate),
                  ),
                ),
                const SizedBox(height: 16),
                SwitchListTile(
                  title: const Text('All Day Event'),
                  value: _isAllDay,
                  onChanged: (value) => setState(() {
                    _isAllDay = value;
                  }),
                ),
                if (!_isAllDay) ...[
                  GestureDetector(
                    onTap: () => _pickTime(true),
                    child: _buildReadOnlyField(
                      label: 'Start Time',
                      value: _startTime != null
                          ? _startTime!.format(context)
                          : 'Select start time',
                    ),
                  ),
                  const SizedBox(height: 16),
                  GestureDetector(
                    onTap: () => _pickTime(false),
                    child: _buildReadOnlyField(
                      label: 'End Time',
                      value: _endTime != null
                          ? _endTime!.format(context)
                          : 'Select end time',
                    ),
                  ),
                ],
                const SizedBox(height: 16),
                _buildTextField(
                  label: 'Google Form Link (Optional)',
                  hint: 'Enter Google Form link',
                  onSaved: (value) => _googleFormLink = value,
                ),
                const SizedBox(height: 20),
                SwitchListTile(
                  title: const Text('Make this event public'),
                  value: _isPublic,
                  onChanged: (value) => setState(() {
                    _isPublic = value;
                  }),
                ),
                const SizedBox(height: 20),
                Center(
                  child: ElevatedButton(
                    onPressed: _createEvent,
                    child: const Text('Create Event'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildReadOnlyField({required String label, required String value}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: const TextStyle(fontWeight: FontWeight.bold)),
        Container(
          margin: const EdgeInsets.symmetric(vertical: 8.0),
          padding: const EdgeInsets.all(12.0),
          decoration: BoxDecoration(
            color: Colors.grey[200],
            border: Border.all(color: Colors.grey[400]!),
            borderRadius: BorderRadius.circular(8.0),
          ),
          child: Text(value),
        ),
      ],
    );
  }

  Widget _buildTextField({
    required String label,
    String? hint,
    String? Function(String?)? validator,
    void Function(String?)? onSaved,
    int maxLines = 1,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: const TextStyle(fontWeight: FontWeight.bold)),
        TextFormField(
          decoration: InputDecoration(hintText: hint),
          validator: validator,
          onSaved: onSaved,
          maxLines: maxLines,
        ),
      ],
    );
  }
}
