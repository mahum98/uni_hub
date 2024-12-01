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
  DateTime _eventDateTime = DateTime.now();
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
      print('Error fetching club name: $e');
      setState(() {
        _clubName = 'Error fetching club name';
      });
    }
  }

  Future<void> _createEvent() async {
    if (_formKey.currentState?.validate() ?? false) {
      _formKey.currentState?.save();

      final event = Event(
        clubID: widget.clubID,
        eventName: _eventName,
        eventType: _eventType,
        description: _description,
        location: _location,
        eventDate: Timestamp.fromDate(_eventDateTime),
        isPublic: _isPublic,
        postedBy: FirebaseAuth.instance.currentUser!.uid,
        postedAt: Timestamp.now(),
      );

      try {
        await _eventCollection.addEvent(event);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
              content:
                  Text('Event "${event.eventName}" created successfully!')),
        );
        Navigator.pop(context, true);
      } catch (e) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to create event: $e')),
        );
      }
    }
  }

  String _formatDateTime(DateTime dateTime) {
    return DateFormat('yyyy-MM-dd HH:mm').format(dateTime);
  }

  Future<void> _pickDateTime() async {
    DateTime? pickedDate = await showDatePicker(
      context: context,
      initialDate: _eventDateTime,
      firstDate: DateTime.now(),
      lastDate: DateTime(2100),
    );

    if (pickedDate == null) return;

    TimeOfDay? pickedTime = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(_eventDateTime),
    );

    if (pickedTime != null) {
      setState(() {
        _eventDateTime = DateTime(
          pickedDate.year,
          pickedDate.month,
          pickedDate.day,
          pickedTime.hour,
          pickedTime.minute,
        );
      });
    }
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
                Card(
                  elevation: 4,
                  margin: const EdgeInsets.symmetric(vertical: 8.0),
                  child: Padding(
                    padding: const EdgeInsets.all(12.0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _buildTextField(
                          label: 'Event Name',
                          hint: 'Enter event name',
                          onSaved: (value) => _eventName = value ?? '',
                          validator: (value) =>
                          value == null || value.isEmpty
                              ? 'Event name is required'
                              : null,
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
                          onSaved: (value) => _description = value ?? '',
                          maxLines: 3,
                        ),
                        const SizedBox(height: 16),
                        _buildTextField(
                          label: 'Location',
                          hint: 'Enter event location',
                          onSaved: (value) => _location = value ?? '',
                          validator: (value) =>
                          value == null || value.isEmpty
                              ? 'Location is required'
                              : null,
                        ),
                      ],
                    ),
                  ),
                ),
                Card(
                  elevation: 4,
                  margin: const EdgeInsets.symmetric(vertical: 8.0),
                  child: Padding(
                    padding: const EdgeInsets.all(12.0),
                    child: _buildDateTimeField(
                      label: 'Event Date & Time',
                      value: _formatDateTime(_eventDateTime),
                      onTap: _pickDateTime,
                    ),
                  ),
                ),
                SwitchListTile(
                  title: const Text('Make this event public'),
                  value: _isPublic,
                  onChanged: (value) => setState(() {
                    _isPublic = value;
                  }),
                ),
                const SizedBox(height: 20),
                Align(
                  alignment: Alignment.center,
                  child: ElevatedButton(
                    onPressed: _createEvent,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Theme.of(context).colorScheme.primary,
                      padding: const EdgeInsets.symmetric(
                        vertical: 14,
                        horizontal: 24,
                      ),
                    ),
                    child: const Text(
                      'Create Event',
                      style: TextStyle(fontSize: 16),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildReadOnlyField(String label, String value) {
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
          child: Text(value, style: const TextStyle(fontSize: 16)),
        ),
      ],
    );
  }

  Widget _buildTextField({
    required String label,
    String? hint,
    void Function(String?)? onSaved,
    String? Function(String?)? validator,
    int maxLines = 1,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: const TextStyle(fontWeight: FontWeight.bold)),
        TextFormField(
          decoration: InputDecoration(hintText: hint),
          maxLines: maxLines,
          onSaved: onSaved,
          validator: validator,
        ),
      ],
    );
  }

  Widget _buildDateTimeField({
    required String label,
    required String value,
    required VoidCallback onTap,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: const TextStyle(fontWeight: FontWeight.bold)),
        GestureDetector(
          onTap: onTap,
          child: Container(
            margin: const EdgeInsets.symmetric(vertical: 8.0),
            padding: const EdgeInsets.all(12.0),
            decoration: BoxDecoration(
              color: Colors.grey[200],
              border: Border.all(color: Colors.grey[400]!),
              borderRadius: BorderRadius.circular(8.0),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(value, style: const TextStyle(fontSize: 16)),
                const Icon(Icons.calendar_today),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
