import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:intl/intl.dart';
import 'package:uni_hub/components/event.dart';
import 'package:uni_hub/services/cloudinary_service.dart';

class EventCreationPage extends StatefulWidget {
  final String clubID;

  const EventCreationPage({Key? key, required this.clubID}) : super(key: key);

  @override
  _EventCreationPageState createState() => _EventCreationPageState();
}

class _EventCreationPageState extends State<EventCreationPage> {
  final _formKey = GlobalKey<FormState>();
  File? _selectedImage;
  String? _eventImgUrl;

  // Form Fields
  String _eventName = '';
  String _eventType = Event.allowedEventTypes.first;
  String _description = '';
  String _location = '';
  bool _isPublic = false;
  DateTime _eventDate = DateTime.now();
  TimeOfDay? _startTime;
  TimeOfDay? _endTime;
  bool _isAllDay = false;
  String? _googleFormLink;
  String _clubName = 'Fetching...';
  int _availableAttendees = 0;

  List<Map<String, dynamic>> _registrationFormQuestions = [];

  @override
  void initState() {
    super.initState();
    _fetchClubName();
  }

  Future<void> _fetchClubName() async {
    try {
      final clubsCollection = FirebaseFirestore.instance.collection('clubs');
      final clubDoc = await clubsCollection.doc(widget.clubID).get();

      setState(() {
        _clubName = clubDoc.data()?['clubName'] ?? 'Unknown Club';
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
  }

  void _addRegistrationQuestion() {
    if (_registrationFormQuestions.length >= 4) {
      _showSnackbar('You can add a maximum of 4 questions.');
      return;
    }
    setState(() {
      _registrationFormQuestions.add({
        'question': '',
        'isRequired': false,
        'type': 'checkbox',
      });
    });
  }

  void _deleteRegistrationQuestion(int index) {
    setState(() {
      if (index >= 0 && index < _registrationFormQuestions.length) {
        _registrationFormQuestions.removeAt(index);
      }
    });
    _showSnackbar('Last question deleted.');
  }

  void _updateRegistrationQuestion(int index, String field, dynamic value) {
    setState(() {
      _registrationFormQuestions[index][field] = value;
    });
  }

  Future<void> _createEvent() async {
    if (!(_formKey.currentState?.validate() ?? false)) {
      return; // Stop execution if form validation fails
    }

    _formKey.currentState?.save();

    // Time validation
    if (!_isAllDay) {
      if (_startTime == null || _endTime == null) {
        _showSnackbar('Please select both start and end times.');
        return;
      }
      if (_endTime!.hour < _startTime!.hour ||
          (_endTime!.hour == _startTime!.hour &&
              _endTime!.minute <= _startTime!.minute)) {
        _showSnackbar('End time must be after start time.');
        return;
      }
    }

    // Generate unique event ID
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
      startTime: _isAllDay
          ? null
          : Timestamp.fromDate(DateTime(_eventDate.year, _eventDate.month,
              _eventDate.day, _startTime!.hour, _startTime!.minute)),
      endTime: _isAllDay
          ? null
          : Timestamp.fromDate(DateTime(_eventDate.year, _eventDate.month,
              _eventDate.day, _endTime!.hour, _endTime!.minute)),
      isAllDay: _isAllDay,
      isPublic: _isPublic,
      postedBy: FirebaseAuth.instance.currentUser!.uid,
      postedAt: Timestamp.now(),
      googleFormLink: _googleFormLink,
      happened: false,
      eventImgUrl: _eventImgUrl ?? "no image",
      availableAttendees: _availableAttendees,
    );

    try {
      // Save event to Firestore
      await FirebaseFirestore.instance
          .collection('events')
          .doc(eventID)
          .set(event.toMap());
      _showSnackbar('Event "${event.eventName}" created successfully!');
      Navigator.pop(context, true); // Navigate back with success status
    } catch (e) {
      _showSnackbar('Failed to create event: ${e.toString()}');
    }
  }

  void _showSnackbar(String message) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _pickAndUploadImage() async {
    final result = await FilePicker.platform.pickFiles(type: FileType.image);

    if (result != null && result.files.isNotEmpty) {
      final file = File(result.files.first.path!);

      // Upload to Cloudinary
      final uploadedUrl = await uploadEventImgToCloudinary(file);

      if (uploadedUrl != null) {
        setState(() {
          _selectedImage = file;
          _eventImgUrl = uploadedUrl; // Set the Cloudinary image URL
        });
        _showSnackbar("Image uploaded successfully!");
      } else {
        _showSnackbar("Failed to upload image.");
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Create New Event'),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16.0),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Create Event for $_clubName',
                  style: Theme.of(context).textTheme.headlineMedium),
              const SizedBox(height: 20),
              _buildTextField(
                label: 'Event Name',
                hint: 'Enter event name',
                validator: (value) => value == null || value.isEmpty
                    ? 'Event name is required'
                    : null,
                onSaved: (value) => _eventName = value ?? '',
              ),
              const SizedBox(height: 16),
              _buildTextField(
                label: 'Maximum Attendees',
                hint: 'Enter maximum attendees',
                /*validator: (value) {
                  if (value == null || value.isEmpty) {
                    return 'Maximum attendees is required';
                  }
                  final attendees = int.tryParse(value);
                  if (attendees == null || attendees <= 0) {
                    return 'Enter a valid positive number';
                  }
                  return null;
                },*/
                onSaved: (value) =>
                    _availableAttendees = int.tryParse(value ?? '-1') ?? -1,
                maxLines: 1,
              ),
              const SizedBox(height: 16),
              DropdownButtonFormField<String>(
                value: _eventType,
                decoration: const InputDecoration(labelText: 'Event Type'),
                items: Event.allowedEventTypes.map((type) {
                  return DropdownMenuItem(value: type, child: Text(type));
                }).toList(),
                onChanged: (value) => setState(() => _eventType = value!),
                onSaved: (value) => _eventType = value!,
              ),
              const SizedBox(height: 16),
              _buildTextField(
                label: 'Description',
                hint: 'Enter event description',
                maxLines: 3,
                onSaved: (value) => _description = value ?? '',
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text("Event Image"),
                  const SizedBox(height: 8),
                  _selectedImage == null
                      ? const Text("No image selected.")
                      : Image.file(_selectedImage!, height: 150),
                  const SizedBox(height: 8),
                  ElevatedButton.icon(
                    onPressed: _pickAndUploadImage,
                    icon: const Icon(Icons.image),
                    label: const Text("Upload Image"),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              _buildTextField(
                label: 'Location',
                hint: 'Enter event location',
                validator: (value) => value == null || value.isEmpty
                    ? 'Location is required'
                    : null,
                onSaved: (value) => _location = value ?? '',
              ),
              const SizedBox(height: 16),
              GestureDetector(
                onTap: _pickDate,
                child: _buildReadOnlyField(
                    label: 'Event Date',
                    value: DateFormat('yyyy-MM-dd').format(_eventDate)),
              ),
              const SizedBox(height: 16),
              SwitchListTile(
                title: const Text('All Day Event'),
                value: _isAllDay,
                onChanged: (value) => setState(() => _isAllDay = value),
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
                label: 'Add Link (optional)',
                hint: 'Paste link',
                onSaved: (value) => _googleFormLink = value,
              ),
              const SizedBox(height: 20),
              SwitchListTile(
                title: const Text('Make this event public'),
                value: _isPublic,
                onChanged: (value) => setState(() => _isPublic = value),
              ),
              const SizedBox(height: 20),
              Column(
                children:
                    List.generate(_registrationFormQuestions.length, (index) {
                  return _buildRegistrationFormQuestion(
                      index, _registrationFormQuestions[index]);
                }),
              ),
              if (_registrationFormQuestions.length < 4)
                Center(
                  child: ElevatedButton(
                    onPressed: _addRegistrationQuestion,
                    child: const Text('Add Registration Question'),
                  ),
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
    );
  }

  Widget _buildRegistrationFormQuestion(
      int index, Map<String, dynamic> question) {
    return Card(
      margin: const EdgeInsets.symmetric(vertical: 8.0),
      child: Padding(
        padding: const EdgeInsets.all(8.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildTextField(
              label: 'Question ${index + 1}',
              hint: 'Enter question text',
              onSaved: (value) =>
                  _updateRegistrationQuestion(index, 'question', value ?? ''),
            ),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text('Required?'),
                Switch(
                  value: question['isRequired'],
                  onChanged: (value) =>
                      _updateRegistrationQuestion(index, 'isRequired', value),
                ),
                const Text('Type:'),
                DropdownButton<String>(
                  value: question['type'],
                  onChanged: (value) =>
                      _updateRegistrationQuestion(index, 'type', value),
                  items: const [
                    DropdownMenuItem(
                        value: 'checkbox', child: Text('Checkbox')),
                    DropdownMenuItem(value: 'text', child: Text('Text')),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 6.0),
            Align(
              alignment: Alignment.centerRight,
              child: IconButton(
                onPressed: () {
                  // Pass the specific index for this card
                  _deleteRegistrationQuestion(index);
                },
                icon: const Icon(Icons.delete),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildReadOnlyField({required String label, required String value}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label),
        Container(
          margin: const EdgeInsets.symmetric(vertical: 10.0),
          padding: const EdgeInsets.all(12.0),
          decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.surface,
            borderRadius: BorderRadius.circular(30.0),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.2),
                blurRadius: 0.5,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: Text(
            value,
            style: TextStyle(
              color: Theme.of(context).colorScheme.onSurface,
              fontSize: 16.0,
            ),
          ),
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
