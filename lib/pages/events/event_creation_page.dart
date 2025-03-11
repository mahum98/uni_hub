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
import 'package:uni_hub/components/event.dart';
import 'package:uni_hub/services/cloudinary_service.dart';
import 'package:uni_hub/services/prediction_service.dart';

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
  double _duration = 2.0; // Default duration
  bool _isIndoor = false;
  double _predictedAttendance = -1.0;
  double? _attendancePercentage;
  List<String> _reasons = [];
  String? _optimalSlot;
  double? _maxAttendance;
  String? _recommendation;
  bool _isLoading = false;
  List<Map<String, dynamic>> _suggestedTimeslots = [];
  EventCollection eventCollection = EventCollection();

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
    'maxStartDateYears': 1,
    'maxRegistrationLimit': 500,
    'minHour': 1, // 1 AM  // for rare maybe online events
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
            'Start time must be at least ${_constraints['startTimeBufferHours']!} hour${_constraints['startTimeBufferHours']! >
                1 ? 's' : ''} from now.');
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

    final eventID = FirebaseFirestore.instance
        .collection('events')
        .doc()
        .id;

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
      Fluttertoast.showToast(
          msg: 'Event "${event.eventName}" created successfully!');
      Navigator.pop(context, true);
    } catch (e) {
      print('Error saving event to Firestore: $e'); // Debug
      Fluttertoast.showToast(msg: 'Failed to create event: $e');
    }
  }

  Future<void> _predictAttendance() async {
    print("Starting _predictAttendance");

    if (_eventDate == null || _startTime == null) {
      print("Missing date or time, setting _predictedAttendance to -1.0");
      setState(() => _predictedAttendance = -1.0);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Please select a date and time')),
      );
      return;
    }

    setState(() => _isLoading = true);

    try {
      final eventDate = _eventDate!.toIso8601String().split('T')[0];
      final eventTime = "${_startTime!.hour.toString().padLeft(2, '0')}:${_startTime!.minute.toString().padLeft(2, '0')}:00";
      print("Event Date: $eventDate, Event Time: $eventTime");

      final predictionService = PredictionService();
      print("Making prediction request with registrationLimit: $_registrationLimit");

      final predictionResult = await predictionService.makePrediction(
        eventDate: eventDate,
        eventTime: eventTime,
        duration: _duration,
        indoorOutdoor: _isIndoor,
        eventType: _eventType ?? 'default',
        registrationLimit: _registrationLimit, // Should be 100
      );

      print("Prediction Result: $predictionResult");

      double predictedAttendance;
      double? attendancePercentage;
      List<String> reasons = [];

      if (predictionResult['predicted_attendance'] is List) {
        predictedAttendance = (predictionResult['predicted_attendance'][0] as num).toDouble();
      } else {
        predictedAttendance = (predictionResult['predicted_attendance'] as num).toDouble();
      }

      if (predictionResult['attendance_percentage'] != null) {
        attendancePercentage = (predictionResult['attendance_percentage'] as num).toDouble();
      }

      if (predictionResult['reasons'] != null && predictionResult['reasons'] is List) {
        reasons = (predictionResult['reasons'] as List).map((item) => item.toString()).toList();
      }

      setState(() {
        _predictedAttendance = predictedAttendance;
        _attendancePercentage = attendancePercentage;
        _reasons = reasons;
        _isLoading = false;
        print("Updated _predictedAttendance to $_predictedAttendance, _attendancePercentage to $_attendancePercentage, _reasons to $_reasons");
      });

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Predicted Attendance: ${_predictedAttendance.toStringAsFixed(0)}'
                '${attendancePercentage != null ? ', Attendance %: ${attendancePercentage.toStringAsFixed(1)}%' : ''}',
          ),
        ),
      );
    } catch (e) {
      print("Error in _predictAttendance: $e");
      setState(() {
        _predictedAttendance = -1.0;
        _attendancePercentage = null;
        _reasons = [];
        _isLoading = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Prediction failed. Please try again.')),
      );
    }
  }
  Future<void> _suggestTimeslot() async {
    print("Starting _suggestTimeslot");
    if (_eventDate == null || _startTime == null) {
      print("Missing date or time, clearing _suggestedTimeslots");
      setState(() => _suggestedTimeslots = []);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Please select a date and time')),
      );
      return;
    }

    setState(() => _isLoading = true);
    try {
      final eventDate = _eventDate!.toIso8601String().split('T')[0];
      final eventTime = "${_startTime!.hour.toString().padLeft(
          2, '0')}:${_startTime!.minute.toString().padLeft(2, '0')}:00";
      print("Event Date: $eventDate, Event Time: $eventTime");

      final predictionService = PredictionService();
      print("Making suggestion request");
      final suggestionResult = await predictionService.suggestTimeslot(
        eventDate: eventDate,
        eventTime: eventTime,
        duration: _duration,
        indoorOutdoor: _isIndoor,
        eventType: _eventType ?? 'default',
        registrationLimit: _registrationLimit,
      );
      print("Suggestion Result: $suggestionResult");

      setState(() {
        _suggestedTimeslots = suggestionResult;
        _isLoading = false;
        print("Updated _suggestedTimeslots to $_suggestedTimeslots");
      });

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
            content: Text('Suggested ${suggestionResult.length} timeslot(s)')),
      );
    } catch (e) {
      print("Error in _suggestTimeslot: $e");
      setState(() {
        _suggestedTimeslots = [];
        _isLoading = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Suggestion failed. Please try again.')),
      );
    }
  }
  TextEditingController _registrationLimitController = TextEditingController(text: '100');

  void _updateRegistrationLimit() {
    setState(() {
      _registrationLimit = int.tryParse(_registrationLimitController.text.trim()) ?? 100;
    });
  }


  bool _validateDatesAndTimes(DateTime now, DateTime maxStartDate) {
    if (_eventDate.isAfter(maxStartDate)) {
      Fluttertoast.showToast(
          msg:
          'Start date cannot be more than ${_constraints['maxStartDateYears']!} year${_constraints['maxStartDateYears']! >
              1 ? 's' : ''} from now.');
      return false;
    }
    if (_endDate.isBefore(_eventDate)) {
      Fluttertoast.showToast(msg: 'End date must be on or after start date.');
      return false;
    }
    if (_endDate
        .difference(_eventDate)
        .inDays >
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
            'Start time must be at least ${_constraints['startTimeBufferHours']!} hour${_constraints['startTimeBufferHours']! >
                1 ? 's' : ''} from now.');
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
    // Calculate duration from startTime and endTime if not all-day
    int? duration;
    if (!_isAllDay && _startTime != null && _endTime != null) {
      final start = DateTime(_eventDate.year, _eventDate.month, _eventDate.day,
          _startTime!.hour, _startTime!.minute);
      final end = DateTime(_eventDate.year, _eventDate.month, _eventDate.day,
          _endTime!.hour, _endTime!.minute);
      duration =
          ((end
              .difference(start)
              .inMinutes) / 60).round(); // Duration in hours
    } else {
      duration = 2; // Default duration of 2 hours for all-day events
    }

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
      qrCode: qrCode,
      duration: duration,
      // Add calculated duration
      isIndoor: _isIndoor,
      // Add indoor/outdoor boolean (from state)
      attendance: 0, // Default to 0 for new events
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
              builder: (context) =>
                  AlertDialog(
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
      body: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              Theme
                  .of(context)
                  .colorScheme
                  .primary
                  .withOpacity(0.1),
              Colors.white,
            ],
          ),
        ),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16.0),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Header
                Card(
                  elevation: 2,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(16.0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Create Event for $_clubName',
                            style: Theme
                                .of(context)
                                .textTheme
                                .headlineSmall
                                ?.copyWith(
                              fontWeight: FontWeight.bold,
                              color: Theme
                                  .of(context)
                                  .colorScheme
                                  .primary,
                            )),
                        const SizedBox(height: 8),
                        Text(
                          'Fill in the details below to create your event',
                          style:
                          Theme
                              .of(context)
                              .textTheme
                              .bodyMedium
                              ?.copyWith(
                            color: Colors.grey[600],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),

                const SizedBox(height: 24),

                // Basic Information Section
                _buildSectionHeader(
                    context, 'Basic Information', Icons.info_outline),
                Card(
                  elevation: 1,
                  margin: const EdgeInsets.symmetric(vertical: 8),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(14.0),
                    child: Column(
                      children: [
                        _buildTextField(
                          label: 'Event Name',
                          hint: 'Enter event name',
                          prefixIcon: Icons.event,
                          maxLength: 50,
                          validator: (value) =>
                          value == null || value.isEmpty
                              ? 'Event name is required'
                              : null,
                          onSaved: (value) => _eventName = value ?? '',
                        ),
                        const SizedBox(height: 16),
                        _buildDropdownField(
                          label: 'Event Type',
                          prefixIcon: Icons.category,
                          value: _eventType,
                          items: Event.allowedEventTypes.map((type) {
                            return DropdownMenuItem(
                                value: type, child: Text(type));
                          }).toList(),
                          onChanged: (value) =>
                              setState(() => _eventType = value!),
                          onSaved: (value) => _eventType = value!,
                        ),
                        const SizedBox(height: 16),
                        _buildTextField(
                          label: 'Description',
                          hint: 'Enter event description',
                          prefixIcon: Icons.description,
                          maxLength: 500,
                          maxLines: 3,
                          onSaved: (value) => _description = value ?? '',
                        ),
                      ],
                    ),
                  ),
                ),

                const SizedBox(height: 16),

                // Location & Venue Section
                _buildSectionHeader(
                    context, 'Location & Venue', Icons.location_on),
                Card(
                  elevation: 1,
                  margin: const EdgeInsets.symmetric(vertical: 8),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(14.0),
                    child: Column(
                      children: [
                        _buildTextField(
                          label: 'Location',
                          hint: 'Enter event location',
                          prefixIcon: Icons.place,
                          maxLength: 100,
                          validator: (value) =>
                          value == null || value.isEmpty
                              ? 'Location is required'
                              : null,
                          onSaved: (value) => _location = value ?? '',
                        ),
                        const SizedBox(height: 16),
                        Container(
                          padding: EdgeInsets.symmetric(vertical: 4),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(8),
                            color: Colors.grey[100],
                          ),
                          child: ListTile(
                            leading: Icon(Icons.home_work,
                                color: Theme
                                    .of(context)
                                    .colorScheme
                                    .primary),
                            title: Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text('Outdoor', style: TextStyle(fontSize: 14)),
                                Switch(
                                  value: _isIndoor ?? true,
                                  activeColor:
                                  Theme
                                      .of(context)
                                      .colorScheme
                                      .primary,
                                  onChanged: (value) =>
                                      setState(() => _isIndoor = value),
                                ),
                                Text('Indoor', style: TextStyle(fontSize: 14)),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),

                const SizedBox(height: 16),

                // Date & Time Section
                _buildSectionHeader(context, 'Date & Time', Icons.schedule),
                Card(
                  elevation: 1,
                  margin: const EdgeInsets.symmetric(vertical: 8),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(14.0),
                    child: Column(
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: GestureDetector(
                                onTap: () => _pickDate(true),
                                child: _buildReadOnlyField(
                                  label: 'Start Date',
                                  value: DateFormat('yyyy-MM-dd')
                                      .format(_eventDate),
                                  prefixIcon: Icons.calendar_today,
                                ),
                              ),
                            ),
                            const SizedBox(width: 16),
                            Expanded(
                              child: GestureDetector(
                                onTap: () => _pickDate(false),
                                child: _buildReadOnlyField(
                                  label: 'End Date',
                                  value:
                                  DateFormat('yyyy-MM-dd').format(_endDate),
                                  prefixIcon: Icons.calendar_month,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 16),
                        Container(
                          padding: EdgeInsets.symmetric(vertical: 8),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(8),
                            color: Colors.grey[100],
                          ),
                          child: SwitchListTile(
                            title: const Text('All Day Event'),
                            secondary: Icon(Icons.access_time,
                                color: Theme
                                    .of(context)
                                    .colorScheme
                                    .primary),
                            value: _isAllDay,
                            activeColor: Theme
                                .of(context)
                                .colorScheme
                                .primary,
                            onChanged: (value) =>
                                setState(() => _isAllDay = value),
                          ),
                        ),
                        if (!_isAllDay) ...[
                          const SizedBox(height: 16),
                          Row(
                            children: [
                              Expanded(
                                child: GestureDetector(
                                  onTap: () => _pickTime(true),
                                  child: _buildReadOnlyField(
                                    label: 'Start Time',
                                    value: _startTime?.format(context) ??
                                        'Select time',
                                    hintText: 'Tap to choose',
                                    isError: _startTime == null,
                                    prefixIcon: Icons.access_time,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 16),
                              Expanded(
                                child: GestureDetector(
                                  onTap: () => _pickTime(false),
                                  child: _buildReadOnlyField(
                                    label: 'End Time',
                                    value: _endTime?.format(context) ??
                                        'Select time',
                                    hintText: 'Tap to choose',
                                    isError: _isEndTimeInvalid(),
                                    prefixIcon: Icons.access_time_filled,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                        const SizedBox(height: 16),
                        _buildTextField(
                          label: 'Duration (hours)',
                          hint: 'Enter event duration',
                          prefixIcon: Icons.timelapse,
                          keyboardType: TextInputType.numberWithOptions(
                              decimal: true),
                          // Allow decimals
                          onChanged: (value) {
                            setState(() {
                              _duration = double.tryParse(value) ??
                                  1.0; // Default to 1.0 if invalid
                            });
                          },
                        ),
                      ],
                    ),
                  ),
                ),

                const SizedBox(height: 16),

                // Registration Section
                _buildSectionHeader(
                    context, 'Registration', Icons.app_registration),
                Card(
                  elevation: 1,
                  margin: const EdgeInsets.symmetric(vertical: 8),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(14.0),
                    child: Column(
                      children: [
                        _buildTextField(
                          label: 'Registration Limit',
                          hint: 'Maximum number of attendees',
                          prefixIcon: Icons.people,
                          maxLength: 6,
                          keyboardType: TextInputType.number,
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
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                'Registration Questions',
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w500,
                                  color: Theme
                                      .of(context)
                                      .colorScheme
                                      .primary,
                                ),
                              ),
                            ),
                            if (_registrationFormQuestions.length < 4)
                              TextButton.icon(
                                onPressed: _addRegistrationQuestion,
                                icon: Icon(Icons.add),
                                label: Text('Add Question'),
                              ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        ...List.generate(_registrationFormQuestions.length,
                                (index) {
                              return Card(
                                margin: EdgeInsets.only(bottom: 8),
                                color: Colors.grey[50],
                                child: _buildRegistrationFormQuestion(
                                    index, _registrationFormQuestions[index]),
                              );
                            }),
                        const SizedBox(height: 16),
                        Container(
                          padding: EdgeInsets.symmetric(vertical: 8),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(8),
                            color: Colors.grey[100],
                          ),
                          child: SwitchListTile(
                            title: const Text('Enable Attendance Tracking'),
                            secondary: Icon(Icons.check_circle_outline,
                                color: Theme
                                    .of(context)
                                    .colorScheme
                                    .primary),
                            value: _enableAttendance,
                            activeColor: Theme
                                .of(context)
                                .colorScheme
                                .primary,
                            onChanged: (value) {
                              setState(() {
                                _enableAttendance = value;
                              });
                            },
                          ),
                        ),
                      ],
                    ),
                  ),
                ),

                const SizedBox(height: 16),
                // Attendance Prediction
                // Attendance Prediction
                Card(
                  elevation: 2,
                  color: Theme.of(context).colorScheme.onPrimary.withOpacity(0.1),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(16.0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Text(
                          "Attendance Prediction",
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                            color: Theme.of(context).colorScheme.primary,
                          ),
                        ),
                        SizedBox(height: 12),
                        Text(
                          "Use our AI to predict potential attendance for your event",
                          textAlign: TextAlign.center,
                          style: TextStyle(color: Colors.grey[700]),
                        ),
                        SizedBox(height: 16),
                        ElevatedButton.icon(
                          onPressed: () {
                            print("Predict Attendance button pressed");
                            _updateRegistrationLimit();
                            _predictAttendance();
                          },
                          icon: const Icon(Icons.analytics),
                          label: const Text("Predict Attendance"),
                          style: ElevatedButton.styleFrom(
                            minimumSize: Size(MediaQuery.of(context).size.width * 0.8, 45),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(8),
                            ),
                          ),
                        ),
                        SizedBox(height: 16),
                        ConstrainedBox(
                          constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.9),
                          child: Container(
                            padding: EdgeInsets.symmetric(vertical: 12, horizontal: 16),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(
                                color: _predictedAttendance == -1.0
                                    ? Colors.grey[300]!
                                    : Theme.of(context).colorScheme.primary,
                              ),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.center,
                              children: [
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Icon(
                                      _predictedAttendance == -1.0
                                          ? Icons.info_outline
                                          : Icons.people,
                                      color: _predictedAttendance == -1.0
                                          ? Colors.grey[600]
                                          : Theme.of(context).colorScheme.primary,
                                    ),
                                    SizedBox(width: 12),
                                    Flexible(
                                      child: Text(
                                        _predictedAttendance == -1.0
                                            ? "Fill all fields for prediction"
                                            : "Predicted Attendance: ${_predictedAttendance!.toStringAsFixed(0)} people",
                                        style: TextStyle(
                                          fontSize: 16,
                                          fontWeight: FontWeight.w500,
                                          color: _predictedAttendance == -1.0
                                              ? Colors.grey[600]
                                              : Theme.of(context).colorScheme.primary,
                                        ),
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                  ],
                                ),
                                if (_attendancePercentage != null) ...[
                                  SizedBox(height: 8),
                                  Text(
                                    "Attendance %: ${_attendancePercentage!.toStringAsFixed(1)}%",
                                    style: TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.w500,
                                      color: Theme.of(context).colorScheme.primary,
                                    ),
                                  ),
                                ],
                                if (_reasons.isNotEmpty) ...[
                                  SizedBox(height: 8),
                                  Text(
                                    "Reasons:",
                                    style: TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.w500,
                                      color: Theme.of(context).colorScheme.primary,
                                    ),
                                  ),
                                  ..._reasons.map((reason) => Padding(
                                    padding: const EdgeInsets.only(left: 16.0, top: 4.0),
                                    child: Text(
                                      '- $reason',
                                      style: TextStyle(
                                        fontSize: 14,
                                        color: Colors.grey[700],
                                      ),
                                    ),
                                  )).toList(),
                                ],
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                SizedBox(height: 16),
                Card(
                  elevation: 2,
                  color:
                  Theme
                      .of(context)
                      .colorScheme
                      .onPrimary
                      .withOpacity(0.1),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(16.0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Text(
                          "Suggest Optimal Timeslot",
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                            color: Theme
                                .of(context)
                                .colorScheme
                                .primary,
                          ),
                        ),
                        SizedBox(height: 12),
                        Text(
                          "Find the best timeslot for your event in the next 7 days",
                          textAlign: TextAlign.center,
                          style: TextStyle(color: Colors.grey[700]),
                        ),
                        SizedBox(height: 16),
                        ElevatedButton.icon(
                          onPressed: () {
                            print("Suggest Timeslot button pressed");
                            _suggestTimeslot();
                          },
                          icon: const Icon(Icons.schedule),
                          label: const Text("Suggest Timeslot"),
                          style: ElevatedButton.styleFrom(
                            minimumSize: Size(200, 45),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(8),
                            ),
                          ),
                        ),
                        SizedBox(height: 16),
                        if (_suggestedTimeslots.isNotEmpty) ...[
                          Text(
                            "Suggested Timeslots:",
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                              color: Theme
                                  .of(context)
                                  .colorScheme
                                  .primary,
                            ),
                          ),
                          SizedBox(height: 8),
                          ..._suggestedTimeslots
                              .map((timeslot) =>
                              Padding(
                                padding: const EdgeInsets.symmetric(
                                    vertical: 4.0),
                                child: Container(
                                  padding: EdgeInsets.symmetric(
                                      vertical: 8, horizontal: 12),
                                  decoration: BoxDecoration(
                                    color: Colors.white,
                                    borderRadius: BorderRadius.circular(8),
                                    border: Border.all(
                                      color: Theme
                                          .of(context)
                                          .colorScheme
                                          .primary,
                                    ),
                                  ),
                                  child: Row(
                                    mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                    children: [
                                      Text(
                                        "${timeslot['event_date']} at ${timeslot['event_time']}",
                                        style: TextStyle(
                                          fontSize: 14,
                                          color: Theme
                                              .of(context)
                                              .colorScheme
                                              .primary,
                                        ),
                                      ),
                                      Text(
                                        "${timeslot['predicted_attendance']} people",
                                        style: TextStyle(
                                          fontSize: 14,
                                          fontWeight: FontWeight.bold,
                                          color: Theme
                                              .of(context)
                                              .colorScheme
                                              .primary,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ))
                              .toList(),
                        ] else
                          Text(
                            "Press the button to see suggestions",
                            style: TextStyle(
                                fontSize: 14, color: Colors.grey[600]),
                          ),
                      ],
                    ),
                  ),
                ),

                const SizedBox(height: 24),

                // Additional Section
                _buildSectionHeader(
                    context, 'Additional Details', Icons.more_horiz),
                Card(
                  elevation: 1,
                  margin: const EdgeInsets.symmetric(vertical: 8),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(14.0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          "Event Image",
                          style: TextStyle(
                            fontWeight: FontWeight.w500,
                            fontSize: 16,
                          ),
                        ),
                        const SizedBox(height: 12),
                        Container(
                          height: 150,
                          width: double.infinity,
                          decoration: BoxDecoration(
                            color: Colors.grey[200],
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: Colors.grey[300]!),
                          ),
                          child: _selectedImage == null
                              ? Center(
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(Icons.image,
                                    size: 48, color: Colors.grey),
                                SizedBox(height: 8),
                                Text("No image selected"),
                              ],
                            ),
                          )
                              : ClipRRect(
                            borderRadius: BorderRadius.circular(12),
                            child: Image.file(
                              _selectedImage!,
                              fit: BoxFit.cover,
                            ),
                          ),
                        ),
                        const SizedBox(height: 12),
                        Center(
                          child: ElevatedButton.icon(
                            onPressed: _pickAndUploadImage,
                            icon: const Icon(Icons.upload),
                            label: const Text("Upload Image"),
                            style: ElevatedButton.styleFrom(
                              foregroundColor: Colors.white,
                              backgroundColor:
                              Theme
                                  .of(context)
                                  .colorScheme
                                  .secondary,
                            ),
                          ),
                        ),
                        const SizedBox(height: 24),
                        _buildTextField(
                          label: 'Add Link (optional)',
                          hint: 'Paste event link',
                          prefixIcon: Icons.link,
                          maxLength: 200,
                          onSaved: (value) => _link = value,
                        ),
                        const SizedBox(height: 16),
                        Container(
                          padding: EdgeInsets.symmetric(vertical: 8),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(8),
                            color: Colors.grey[100],
                          ),
                          child: SwitchListTile(
                            title: const Text('Make this event public'),
                            secondary: Icon(Icons.public,
                                color: Theme
                                    .of(context)
                                    .colorScheme
                                    .primary),
                            value: _isPublic,
                            activeColor: Theme
                                .of(context)
                                .colorScheme
                                .primary,
                            onChanged: (value) =>
                                setState(() => _isPublic = value),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),

                const SizedBox(height: 32),

                // Submit Button
                Container(
                  width: double.infinity,
                  child: ElevatedButton(
                    onPressed: _createEvent,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 16.0),
                      child: Text(
                        'Create Event',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    style: ElevatedButton.styleFrom(
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                  ),
                ),

                const SizedBox(height: 40),
              ],
            ),
          ),
        ),
      ),
    );
  }

// Helper method to create section headers
  Widget _buildSectionHeader(BuildContext context, String title,
      IconData icon) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8.0),
      child: Row(
        children: [
          Icon(
            icon,
            color: Theme
                .of(context)
                .colorScheme
                .primary,
            size: 24,
          ),
          SizedBox(width: 6),
          Text(
            title,
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: Theme
                  .of(context)
                  .colorScheme
                  .primary,
            ),
          ),
        ],
      ),
    );
  }

// Enhanced text field with icon
  Widget _buildTextField({
    required String label,
    required String hint,
    IconData? prefixIcon,
    int? maxLength,
    int maxLines = 1,
    TextInputType? keyboardType,
    String? Function(String?)? validator,
    Function(String?)? onSaved,
    Function(String)? onChanged,
  }) {
    return TextFormField(
      decoration: InputDecoration(
        labelText: label,
        hintText: hint,
        prefixIcon: prefixIcon != null ? Icon(prefixIcon) : null,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
        ),
        contentPadding: EdgeInsets.symmetric(horizontal: 16, vertical: 16),
        counterText: "",
      ),
      maxLength: maxLength,
      maxLines: maxLines,
      keyboardType: keyboardType,
      validator: validator,
      onSaved: onSaved,
      onChanged: onChanged,
    );
  }

// Enhanced read-only field
  Widget _buildReadOnlyField({
    required String label,
    required String value,
    String? hintText,
    IconData? prefixIcon,
    bool isError = false,
  }) {
    return Container(
      decoration: BoxDecoration(
        border: Border.all(
          color: isError ? Colors.red : Colors.grey[400]!,
        ),
        borderRadius: BorderRadius.circular(8),
      ),
      child: ListTile(
        contentPadding: EdgeInsets.symmetric(horizontal: 16, vertical: 4),
        leading: prefixIcon != null ? Icon(prefixIcon) : null,
        title: Text(
          label,
          style: TextStyle(
            fontSize: 12,
            color: Colors.grey[600],
          ),
        ),
        subtitle: Text(
          value,
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w500,
          ),
        ),
        trailing: Icon(Icons.arrow_drop_down),
      ),
    );
  }

// Enhanced dropdown field
  Widget _buildDropdownField({
    required String label,
    required String value,
    required List<DropdownMenuItem<String>> items,
    required Function(String?) onChanged,
    required Function(String?) onSaved,
    IconData? prefixIcon,
  }) {
    return Container(
      decoration: BoxDecoration(
        border: Border.all(color: Colors.grey[400]!),
        borderRadius: BorderRadius.circular(8),
      ),
      child: DropdownButtonFormField<String>(
        value: value,
        items: items,
        onChanged: onChanged,
        onSaved: onSaved,
        decoration: InputDecoration(
          labelText: label,
          prefixIcon: prefixIcon != null ? Icon(prefixIcon) : null,
          border: InputBorder.none,
          contentPadding: EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        ),
        icon: Icon(Icons.arrow_drop_down),
        isExpanded: true,
      ),
    );
  }

  Widget _buildRegistrationFormQuestion(int index,
      Map<String, dynamic> question) {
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

}

// to avoid checking time when comparing dates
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

  final url = Uri.parse('${PredictionService.apiUrl}/train');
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
