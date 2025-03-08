import 'dart:io';
import 'dart:convert';
import 'package:csv/csv.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:fluttertoast/fluttertoast.dart';
import 'package:intl/intl.dart';
import 'package:uni_hub/components/club.dart';
import 'package:uni_hub/components/event.dart';
import 'package:uni_hub/components/notification_model.dart';
import 'package:uni_hub/components/user.dart';
import 'package:uni_hub/services/cloudinary_service.dart';
import 'package:uni_hub/services/fcm.dart';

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
  DateTime _endDate = DateTime.now();
  TimeOfDay? _startTime;
  TimeOfDay? _endTime;
  bool _isAllDay = false;
  String? _link;
  String _clubName = 'Loading...';
  int? _registrationLimit;
  List<Map<String, dynamic>> _registrationFormQuestions = [];
  bool _enableAttendance = false;

  // Constants
  static const _constraints = {
    'startTimeBufferHours': 1,
    'maxEventDurationDays': 365,
    'minEventDurationMinutes': 30,
    'maxStartDateYears': 1,
    'minHour': 1, // 1 AM  // for rare maybe online events say
    'maxHour': 23, // 11 PM
  };
  static const _dateFormat = 'dd-MM-yyyy';

  @override
  void initState() {
    super.initState();
    _endDate = _eventDate;
    _fetchClubName();
  }

  Future<void> _fetchClubName() async {
    try {
      final clubsCollection = FirebaseFirestore.instance.collection('clubs');
      final clubDoc = await clubsCollection.doc(widget.clubID).get();

      _updateState(() {
        _clubName = clubDoc.data()?['clubName'] ?? 'Unknown Club';
      });
    } catch (e) {
      print('Error fetching club name: $e');
      _updateState(() => _clubName = 'Error fetching club name');
    }
  }

  void _updateState(VoidCallback fn) =>
      setState(fn); // for future changes to all setStates e.g.

  Future<void> _pickDate(bool isStartDate) async {
    final now = DateTime.now();
    final maxDate = DateTime(
        now.year + _constraints['maxStartDateYears']!, now.month, now.day);

    final pickedDate = await showDatePicker(
      //locale: Locale('en'),
      context: context,
      initialDate: isStartDate ? _eventDate : _endDate,
      firstDate: now,
      lastDate: maxDate,
    );

    if (pickedDate != null) {
      _updateState(() {
        if (isStartDate) {
          _eventDate = pickedDate;
          _startTime = null;
          _endTime = null;
        } else {
          _endDate = pickedDate;
        }
        if (_endDate.isBefore(_eventDate)) _endDate = _eventDate;
      });
    }
  }

  Future<void> _pickTime(bool isStartTime) async {
    final now = DateTime.now();
    final bufferTime =
        now.add(Duration(hours: _constraints['startTimeBufferHours']!));
    final defaultTime = TimeOfDay(hour: _constraints['minHour']!, minute: 0);

    TimeOfDay initialTime = isStartTime
        ? (_startTime ??
            (_eventDate.isSameDay(now)
                ? TimeOfDay.fromDateTime(bufferTime)
                : defaultTime))
        : (_endTime ?? _startTime ?? defaultTime);

    if (initialTime.hour < _constraints['minHour']!) initialTime = defaultTime;
    if (initialTime.hour > _constraints['maxHour']!)
      initialTime = TimeOfDay(hour: _constraints['maxHour']!, minute: 0);

    final pickedTime = await showTimePicker(
      context: context,
      initialTime: initialTime,
    );

    if (pickedTime == null) return;

    if (!_isValidTime(pickedTime, isStartTime ? now : null)) return;

    _updateState(() {
      isStartTime ? _startTime = pickedTime : _endTime = pickedTime;
      if (_endTime != null && _isEndTimeInvalid()) _endTime = null;
    });
  }

  bool _isValidTime(TimeOfDay time, DateTime? now) {
    if (time.hour < _constraints['minHour']!) {
      Fluttertoast.showToast(msg: 'Events cannot start before 1:00 AM.');
      return false;
    }
    if (time.hour > _constraints['maxHour']! ||
        (time.hour == _constraints['maxHour']! && time.minute > 0)) {
      Fluttertoast.showToast(msg: 'Events cannot start or end after 11:00 PM.');
      return false;
    }
    if (now != null && _eventDate.isSameDay(now)) {
      final selectedDateTime = DateTime(_eventDate.year, _eventDate.month,
          _eventDate.day, time.hour, time.minute);
      final bufferTime =
          now.add(Duration(hours: _constraints['startTimeBufferHours']!));
      if (selectedDateTime.isBefore(bufferTime)) {
        Fluttertoast.showToast(
            msg:
                'Start time must be at least ${_constraints['startTimeBufferHours']!} hour${_constraints['startTimeBufferHours']! > 1 ? 's' : ''} from now.');
        return false;
      }
    }
    return true;
  }

  bool _isEndTimeInvalid() {
    if (_endTime == null || _startTime == null) return false;
    return (_endDate.isSameDay(_eventDate) &&
            _endTime!.hour < _startTime!.hour) ||
        (_endTime!.hour == _startTime!.hour &&
            _endTime!.minute <=
                _startTime!.minute + _constraints['minEventDurationMinutes']!);
  }

  void _addRegistrationQuestion() {
    if (_registrationFormQuestions.length >= 4) {
      Fluttertoast.showToast(msg: 'You can add a maximum of 4 questions.');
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
    Fluttertoast.showToast(msg: 'Question deleted.');
  }

  void _updateRegistrationQuestion(int index, String field, dynamic value) {
    setState(() {
      _registrationFormQuestions[index][field] = value;
    });
  }

  Future<void> _createEvent() async {
    if (!_formKey.currentState!.validate()) return;
    _formKey.currentState!.save();

    final now = DateTime.now();
    final maxStartDate = DateTime(
        now.year + _constraints['maxStartDateYears']!, now.month, now.day);

    if (!_validateDatesAndTimes(now, maxStartDate)) return;

    final eventID = FirebaseFirestore.instance.collection('events').doc().id;

    String? qrCode;
    if (_enableAttendance) {
      qrCode = eventID; // Use eventID as the QR code string
      print('Attendance enabled, qrCode set to: $qrCode');
    } else {
      qrCode = null; // No QR code if attendance is disabled
      print('Attendance disabled, qrCode set to null');
    }

    final event = _buildEvent(eventID, qrCode: qrCode);
    try {
      print('Saving event to Firestore with qrCode: $qrCode'); // Debug
      await EventCollection().eventsRef.doc(eventID).set(event.toMap());
      _sendEventNotification(event.eventName, event.eventID);
      Fluttertoast.showToast(
          msg: 'Event "${event.eventName}" created successfully!');
      Navigator.pop(context, true);
    } catch (e) {
      print('Error saving event to Firestore: $e'); // Debug
      Fluttertoast.showToast(msg: 'Failed to create event: $e');
    }
  }

  bool _validateDatesAndTimes(DateTime now, DateTime maxStartDate) {
    if (_eventDate.isAfter(maxStartDate)) {
      Fluttertoast.showToast(
          msg:
              'Start date cannot be more than ${_constraints['maxStartDateYears']!} year${_constraints['maxStartDateYears']! > 1 ? 's' : ''} from now.');
      return false;
    }
    if (_endDate.isBefore(_eventDate)) {
      Fluttertoast.showToast(msg: 'End date must be on or after start date.');
      return false;
    }
    if (_endDate.difference(_eventDate).inDays >
        _constraints['maxEventDurationDays']!) {
      Fluttertoast.showToast(
          msg:
              'Event duration cannot exceed ${_constraints['maxEventDurationDays']!} days.');
      return false;
    }
    if (!_isAllDay) {
      if (_startTime == null || _endTime == null) {
        Fluttertoast.showToast(msg: 'Please select both start and end times.');
        return false;
      }
      if (_startTime!.hour < _constraints['minHour']! ||
          _endTime!.hour < _constraints['minHour']!) {
        Fluttertoast.showToast(
            msg: 'Events cannot start or end before 1:00 AM.');
        return false;
      }
      if (_startTime!.hour > _constraints['maxHour']! ||
          _endTime!.hour > _constraints['maxHour']! ||
          (_startTime!.hour == _constraints['maxHour']! &&
              _startTime!.minute > 0) ||
          (_endTime!.hour == _constraints['maxHour']! &&
              _endTime!.minute > 0)) {
        Fluttertoast.showToast(
            msg: 'Events cannot start or end after 11:00 PM.');
        return false;
      }

      final startDateTime = DateTime(_eventDate.year, _eventDate.month,
          _eventDate.day, _startTime!.hour, _startTime!.minute);
      /*final endDateTime = DateTime(_eventDate.year, _eventDate.month,
          _eventDate.day, _endTime!.hour, _endTime!.minute);
*/
      if (_eventDate.isSameDay(now) &&
          startDateTime.isBefore(now
              .add(Duration(hours: _constraints['startTimeBufferHours']!)))) {
        Fluttertoast.showToast(
            msg:
                'Start time must be at least ${_constraints['startTimeBufferHours']!} hour${_constraints['startTimeBufferHours']! > 1 ? 's' : ''} from now.');
        return false;
      }
      if (_isEndTimeInvalid()) {
        Fluttertoast.showToast(msg: 'End time must be after start time.');
        return false;
      }
    }
    return true;
  }

  Event _buildEvent(String eventID, {String? qrCode}) {
    // Add qrCodeUrl param
    return Event(
      eventID: eventID,
      clubID: widget.clubID,
      eventName: _eventName,
      eventType: _eventType,
      description: _description,
      location: _location,
      eventDate: Timestamp.fromDate(_eventDate),
      endDate: Timestamp.fromDate(_endDate),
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
      link: _link,
      happened: false,
      eventImgUrl: _eventImgUrl ?? "no image",
      registrationForm: _registrationFormQuestions,
      registrationLimit: _registrationLimit,
      qrCode: qrCode, // Add this
    );
  }

  Future<void> _pickAndUploadImage() async {
    final result = await FilePicker.platform.pickFiles(type: FileType.image);
    if (result != null && result.files.isNotEmpty) {
      final file = File(result.files.first.path!);
      final uploadedUrl = await uploadEventImgToCloudinary(file);
      if (uploadedUrl != null) {
        setState(() {
          _selectedImage = file;
          _eventImgUrl = uploadedUrl;
        });
        Fluttertoast.showToast(msg: "Image uploaded successfully!");
      } else {
        Fluttertoast.showToast(msg: "Failed to upload image.");
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Create New Event'),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () async {
            final shouldPop = await showDialog<bool>(
              context: context,
              builder: (context) => AlertDialog(
                title: const Text('Confirm Exit'),
                content: const Text(
                    'Are you sure you want to go back? All entered data will be lost.'),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.pop(context, false),
                    child: const Text('Cancel'),
                  ),
                  TextButton(
                    onPressed: () => Navigator.pop(context, true),
                    child: const Text('Yes'),
                  ),
                ],
              ),
            );
            if (shouldPop ?? false) Navigator.pop(context);
          },
        ),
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
                maxLength: 50,
                validator: (value) => value == null || value.isEmpty
                    ? 'Event name is required'
                    : null,
                onSaved: (value) => _eventName = value ?? '',
              ),
              const SizedBox(height: 16),
              _buildTextField(
                label: 'Registration Limit',
                hint: 'Enter registration limit',
                maxLength: 6,
                validator: (value) {
                  if (value == null || value.isEmpty) return null;
                  final limit = int.tryParse(value);
                  if (limit == null || limit <= 0) {
                    return 'Enter a valid positive number.';
                  }
                  return null;
                },
                onSaved: (value) =>
                    _registrationLimit = int.tryParse(value ?? ''),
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
                maxLength: 500,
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
                maxLength: 100,
                validator: (value) => value == null || value.isEmpty
                    ? 'Location is required'
                    : null,
                onSaved: (value) => _location = value ?? '',
              ),
              const SizedBox(height: 16),
              GestureDetector(
                onTap: () => _pickDate(true),
                child: _buildReadOnlyField(
                  label: 'Start Date',
                  value: DateFormat('yyyy-MM-dd').format(_eventDate),
                ),
              ),
              const SizedBox(height: 16),
              GestureDetector(
                onTap: () => _pickDate(false),
                child: _buildReadOnlyField(
                  label: 'End Date',
                  value: DateFormat('yyyy-MM-dd').format(_endDate),
                ),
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
                    value: _startTime?.format(context) ?? 'Select start time',
                    hintText: 'Tap to choose start time',
                    isError: _startTime == null,
                  ),
                ),
                const SizedBox(height: 16),
                GestureDetector(
                  onTap: () => _pickTime(false),
                  child: _buildReadOnlyField(
                    label: 'End Time',
                    value: _endTime?.format(context) ?? 'Select end time',
                    hintText: 'Tap to choose end time',
                    isError: _isEndTimeInvalid(),
                  ),
                ),
              ],
              const SizedBox(height: 16),
              _buildTextField(
                label: 'Add Link (optional)',
                hint: 'Paste link',
                maxLength: 200,
                onSaved: (value) => _link = value,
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
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text('Enable Attendance Tracking'),
                  Switch(
                    value: _enableAttendance,
                    onChanged: (value) {
                      setState(() {
                        _enableAttendance = value;
                      });
                    },
                  ),
                ],
              ),
              Center(
                child: ElevatedButton(
                  onPressed: _createEvent,
                  child: const Text('Create Event'),
                ),
              ),
              // attendance prediction
              const SizedBox(height: 16),
              // Center(
              //   child: ElevatedButton(
              //     onPressed: _predictAttendance,
              //     child: const Text('Predict Attendance Probability'),
              //   ),
              // ),
              // const SizedBox(height: 16),
              // Center(
              //   child: ElevatedButton(
              //     onPressed: _uploadDummyData,
              //     child: const Text('Upload Dummy Data'),
              //   ),
              // ),
              // const SizedBox(height: 16),
              // Center(
              //   child: ElevatedButton(
              //     onPressed: _uploadEventDataForTraining,
              //     child: const Text('Upload event data for training'),
              //   ),
              // ),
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
              maxLength: 100,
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
            Align(
              alignment: Alignment.centerRight,
              child: IconButton(
                onPressed: () => _deleteRegistrationQuestion(index),
                icon: const Icon(Icons.delete),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildReadOnlyField({
    required String label,
    required String value,
    String? hintText,
    bool isError = false,
  }) {
    final formattedValue = label.contains('Date') && value.isNotEmpty
        ? DateFormat(_dateFormat).format(DateTime.parse(value))
        : value;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: const TextStyle(fontWeight: FontWeight.bold)),
        const SizedBox(height: 8),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          decoration: BoxDecoration(
            border: Border.all(
                color:
                    isError ? Theme.of(context).colorScheme.error : Colors.grey,
                width: 1),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                formattedValue.isNotEmpty ? formattedValue : hintText ?? '',
                style: TextStyle(
                  fontSize: 14,
                  color: formattedValue.isNotEmpty
                      ? Theme.of(context).colorScheme.primary
                      : Theme.of(context).scaffoldBackgroundColor,
                ),
              ),
              Icon(
                label.contains('Time')
                    ? Icons.access_time
                    : Icons.calendar_today,
                color: isError
                    ? Theme.of(context).colorScheme.error
                    : Theme.of(context).scaffoldBackgroundColor,
              ),
            ],
          ),
        ),
        if (isError)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(
              'Invalid or required field',
              style: TextStyle(
                  fontSize: 12, color: Theme.of(context).colorScheme.error),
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
    int? maxLength,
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
          maxLength: maxLength,
        ),
      ],
    );
  }

  Future<void> _predictAttendance() async {
    if ((_startTime == null && !_isAllDay)) {
      Fluttertoast.showToast(msg: 'Please select date and time first.');
      return;
    }

    final url = Uri.parse('http://192.168.1.100:5000/predict');
    final headers = {'Content-Type': 'application/json'};
    final body = jsonEncode({
      'date': DateFormat('dd-MM-yyyy').format(_eventDate),
      'start_time': _startTime?.format(context) ?? '',
      'is_all_day': _isAllDay,
      'registration_limit': _registrationLimit ?? 0,
      'event_type': _eventType,
      'duration': 1, // Add to form if variable
    });

    try {
      final response = await http.post(url, headers: headers, body: body);
      if (response.statusCode == 200) {
        final result = jsonDecode(response.body);
        Fluttertoast.showToast(
            msg:
                'Estimated Attendance: ${result['estimated_attendance'].toStringAsFixed(0)}');
      } else {
        Fluttertoast.showToast(
            msg: 'Prediction failed: ${response.statusCode}');
      }
    } catch (e) {
      Fluttertoast.showToast(msg: 'Error: $e');
    }
  } // helper function (temp)

  // DONT RUN AGAIN ELSE ITLL ADD DUPLICATES
  // (tho its dummy so maybe it doesnt matter)
  Future<void> _uploadDummyData() async {
    try {
      // Load CSV from assets
      final csvString = await rootBundle.loadString('assets/dummy_events.csv');
      final csvData = const CsvToListConverter().convert(csvString);

      // Skip header row
      for (var row in csvData.skip(1)) {
        final dateStr = row[0] as String;
        final startTimeStr = row[1] as String?;
        final isAllDay = (row[2] as int) == 1;
        final attendance = row[3] as int;
        final registrationLimit = row[4] as int;

        final eventDate = DateFormat('dd-MM-yyyy').parse(dateStr);
        final startTime = startTimeStr != null && startTimeStr.isNotEmpty
            ? DateFormat('HH:mm').parse(startTimeStr)
            : null;

        final eventId =
            FirebaseFirestore.instance.collection('events').doc().id;
        final eventRef =
            FirebaseFirestore.instance.collection('events').doc(eventId);

        // Add minimal event data
        await eventRef.set({
          'eventDate': Timestamp.fromDate(eventDate),
          'startTime': startTime != null ? Timestamp.fromDate(startTime) : null,
          'isAllDay': isAllDay,
          'happened': true,
          'registrationLimit': registrationLimit,
        });

        // Simulate registeredUsers subcollection
        final batch = FirebaseFirestore.instance.batch();
        for (int i = 0; i < attendance; i++) {
          final userDoc = eventRef.collection('registeredUsers').doc('user_$i');
          batch.set(userDoc, {'registered': true});
        }
        await batch.commit();
      }

      Fluttertoast.showToast(msg: 'Dummy data uploaded successfully!');
    } catch (e) {
      Fluttertoast.showToast(msg: 'Error uploading dummy data: $e');
    }
  }

  _sendEventNotification(String eventName, String eventId) async {
    final members = await ClubsCollection().fetchClubMembersIds(widget.clubID);
    for (String mId in members) {
      FirebaseFirestore.instance.collection('notifications').doc().set({
        'receiverId': mId,
        'senderId': eventId,
        'type': 'event',
        'timestamp': DateFormat('MMM d, yyyy, h:mm a').format(DateTime.now()),
        'message': 'New Event added by $_clubName!',
        'isRead': false,
      });
      final fcmToken = await StudentUsersCollection().getFcmToken(mId);
      try {
        await FCMService().sendNotificationViaFCM(
            fcmToken, 'New Event', 'Event $eventName by $_clubName upcoming!', {
          'type': 'event',
          'eventId': eventId,
          'clubId': widget.clubID,
          'eventName': eventName,
        });
        print('all mmbrs notified of event!');
      } on Exception catch (e) {
        print('failed to notify mmbrs of event: $e');
      }
    }
  }
}

// to avoid checking time as well when comparing dates
extension CompareDateOnly on DateTime {
  bool isSameDay(DateTime other) {
    return year == other.year && month == other.month && day == other.day;
  }
}

Future<List<Map<String, dynamic>>> _fetchEventData() async {
  try {
    final snapshot = await FirebaseFirestore.instance
        .collection('events')
        .where('happened', isEqualTo: true)
        .get();

    final events = <Map<String, dynamic>>[];
    for (var doc in snapshot.docs) {
      final data = doc.data();
      final registeredUsersSnapshot = await FirebaseFirestore.instance
          .collection('events')
          .doc(doc.id)
          .collection('registeredUsers')
          .get();
      final attendance = registeredUsersSnapshot.docs.length;

      events.add({
        'date': (data['eventDate'] as Timestamp).toDate(),
        'start_time': data['startTime'] != null
            ? (data['startTime'] as Timestamp).toDate()
            : null,
        'end_time': data['endTime'] != null
            ? (data['endTime'] as Timestamp).toDate()
            : null,
        'is_all_day': data['isAllDay'] ?? false,
        'attendance': attendance,
        'registration_limit': data['registrationLimit'] ?? 0, // 0 if unlimited
      });
    }
    return events;
  } catch (e) {
    print('Error fetching event data: $e');
    return [];
  }
}

// to be placed inside the predict attendance method. separate for now (testing purposes)
Future<void> _uploadEventDataForTraining() async {
  final events = await _fetchEventData();
  if (events.isEmpty) {
    Fluttertoast.showToast(msg: 'No event data to train on.');
    return;
  }

  // Convert DateTime to strings
  final serializedEvents = events
      .map((event) => {
            'date': DateFormat('dd-MM-yyyy').format(event['date'] as DateTime),
            'start_time': event['start_time'] != null
                ? DateFormat('HH:mm').format(event['start_time'] as DateTime)
                : '',
            'end_time': event['end_time'] != null
                ? DateFormat('HH:mm').format(event['end_time'] as DateTime)
                : '',
            'is_all_day': event['is_all_day'],
            'attendance': event['attendance'],
            'registration_limit': event['registration_limit'],
          })
      .toList();

  final url = Uri.parse('http://127.0.0.1:5000/train');
  final headers = {'Content-Type': 'application/json'};
  final body = jsonEncode({'events': serializedEvents});

  try {
    final response = await http.post(url, headers: headers, body: body);
    if (response.statusCode == 200) {
      Fluttertoast.showToast(msg: 'Training data uploaded successfully!');
    } else {
      Fluttertoast.showToast(msg: 'Upload failed: ${response.statusCode}');
    }
  } catch (e) {
    Fluttertoast.showToast(msg: 'Error uploading data: $e');
  }
}
