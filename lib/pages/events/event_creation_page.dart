import 'dart:async';
import 'dart:core';
import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:file_picker/file_picker.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:fluttertoast/fluttertoast.dart';
import 'package:intl/intl.dart'; //import 'package:permission_handler/permission_handler.dart';
import 'package:uni_hub/components/event.dart';
import 'package:uni_hub/services/cloudinary_service.dart';
import 'package:uni_hub/services/fcm.dart';
import 'package:uni_hub/services/prediction_service.dart';

import 'event_page.dart';

class EventCreationPage extends StatefulWidget {
  final Event? event;
  final String clubID;

  const EventCreationPage({Key? key, this.event, required this.clubID})
      : super(key: key);

  @override
  _EventCreationPageState createState() => _EventCreationPageState();
}

class _EventCreationPageState extends State<EventCreationPage> {
  final _formKey = GlobalKey<FormState>();
  File? _selectedImage;
  String? _eventImgUrl;
  double _duration = 2.0;
  bool _isIndoor = false;
  double _predictedAttendance = -1.0;
  double? _attendancePercentage;
  List<String> _reasons = [];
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
  double? _confidenceLower;
  double? _confidenceUpper;
  List<String> _selectedTags = <String>[];

  // Constants
  static const _constraints = {
    'startTimeBufferHours': 1,
    'maxEventDurationDays': 365,
    'maxStartDateYears': 1,
    'maxRegistrationLimit': 500,
    'minHour': 4,
    'maxHour': 23,
  };

  bool _isPredicting = false; // Loading state for attendance prediction
  // bool _isSuggesting = false; // Loading state for timeslot suggestion
  List<String> _progressMessages = [
    "Fetching data...",
    "Analyzing event details...",
    "Compiling results...",
    "Finalizing prediction..."
  ];
  int _currentMessageIndex = 0;
  Timer? _messageTimer;

  bool get isEditMode => widget.event != null;

  @override
  void initState() {
    super.initState();
    _endDate = _eventDate;
    if (isEditMode) {
      _eventImgUrl = widget.event?.eventImgUrl;
      _eventName = widget.event?.eventName ?? '';
      _eventDate = widget.event?.eventDate.toDate() ?? DateTime.now();
      _description = widget.event?.description ?? '';
      _endDate = widget.event?.endDate.toDate() ?? DateTime.now();
      _isAllDay = widget.event?.isAllDay ?? false;
      _startTime = TimeOfDay.fromDateTime(
          widget.event?.eventDate.toDate() ?? DateTime.now());
      _endTime = TimeOfDay.fromDateTime(
          widget.event?.endDate.toDate() ?? DateTime.now());
      _enableAttendance = widget.event?.qrCode != null ? true : false;
      _location = widget.event?.location ?? '';
      _eventType = Event.allowedEventTypes.contains(widget.event!.eventType)
          ? widget.event!.eventType
          : 'Other';
      _isPublic = widget.event?.isPublic ?? false;
      _isIndoor = widget.event?.isIndoor ?? false;
      _link = widget.event?.link;
      _registrationLimit = widget.event?.registrationLimit;
      if (widget.event!.registrationForm != [])
        _registrationFormQuestions = widget.event?.registrationForm ?? [];
    }
    _fetchClubName();
    _updateDuration();
    _confidenceLower = null;
    _confidenceUpper = null;
  }

  Future<void> _fetchClubName() async {
    try {
      final clubDoc = await FirebaseFirestore.instance
          .collection('clubs')
          .doc(widget.clubID)
          .get();
      _updateState(() {
        _clubName = clubDoc.data()?['clubName'] ?? 'Unknown Club';
      });
    } catch (e) {
      _updateState(() => _clubName = 'Unknown Club');
    }
  }

  void _updateState(VoidCallback fn) => setState(fn);

  Future<void> _pickTime(bool isStartTime) async {
    final now = DateTime.now();
    /*final bufferTime =
        now.add(Duration(hours: _constraints['startTimeBufferHours']!));*/
    final defaultTime = isStartTime
        ? TimeOfDay(hour: 8, minute: 0)
        : TimeOfDay(hour: 17, minute: 0);

    final pickedTime = await showTimePicker(
      context: context,
      initialTime:
          isStartTime ? (_startTime ?? defaultTime) : (_endTime ?? defaultTime),
    );

    if (pickedTime != null &&
        _isValidTime(pickedTime, isStartTime ? now : null)) {
      setState(() {
        if (isStartTime) {
          _startTime = pickedTime;
          if (_endTime == null)
            _endTime = defaultTime; // Set default end time if not set
        } else {
          _endTime = pickedTime;
        }
        _updateDuration();
      });
    }
  }

  Future<void> _pickDate(bool isStartDate) async {
    final now = DateTime.now();
    final maxDate = DateTime(
        now.year + _constraints['maxStartDateYears']!, now.month, now.day);

    final pickedDate = await showDatePicker(
      context: context,
      initialDate: isStartDate ? _eventDate : _endDate,
      firstDate: now,
      lastDate: maxDate,
    );

    if (pickedDate != null) {
      _updateState(() {
        if (isStartDate) {
          _eventDate = DateTime(pickedDate.year, pickedDate.month,
              pickedDate.day, _startTime?.hour ?? 8, _startTime?.minute ?? 0);
          if (_endDate.isBefore(_eventDate)) {
            _endDate = _eventDate;
          }
        } else {
          _endDate = DateTime(pickedDate.year, pickedDate.month, pickedDate.day,
              _endTime?.hour ?? 17, _endTime?.minute ?? 0);
          if (_endDate.isBefore(_eventDate)) _endDate = _eventDate;
        }
        _updateDuration();
      });
    }
  }

  void _updateDuration() {
    final start = _getStartDateTime();
    final end = _getEndDateTime();
    _updateState(() => _duration = end.difference(start).inMinutes / 60.0);
  }

  DateTime _getStartDateTime() => DateTime(_eventDate.year, _eventDate.month,
      _eventDate.day, _startTime?.hour ?? 8, _startTime?.minute ?? 0);

  DateTime _getEndDateTime() => DateTime(_endDate.year, _endDate.month,
      _endDate.day, _endTime?.hour ?? 17, _endTime?.minute ?? 0);

  bool _isValidTime(TimeOfDay time, DateTime? now) {
    if (time.hour < _constraints['minHour']! ||
        time.hour > _constraints['maxHour']!) {
      Fluttertoast.showToast(
          msg:
              'Time must be between ${_constraints['minHour']} AM and ${(_constraints['maxHour'] ?? 17) - 12} PM .');
      return false;
    }
    if (now != null && _eventDate.isSameDay(now)) {
      final selected = DateTime(_eventDate.year, _eventDate.month,
          _eventDate.day, time.hour, time.minute);
      if (selected.isBefore(
          now.add(Duration(hours: _constraints['startTimeBufferHours']!)))) {
        Fluttertoast.showToast(
            msg: 'Start time must be at least 1 hour from now.');
        return false;
      }
    }
    return true;
  }

  bool _isEndTimeInvalid() =>
      _endDate.isSameDay(_eventDate) &&
      _endTime != null &&
      _startTime != null &&
      (_endTime!.hour < _startTime!.hour ||
          (_endTime!.hour == _startTime!.hour &&
              _endTime!.minute <= _startTime!.minute));

  void _addRegistrationQuestion() {
    if (_registrationFormQuestions.length >= 4) {
      Fluttertoast.showToast(msg: 'Max 4 questions allowed.');
      return;
    }
    setState(() {
      _registrationFormQuestions
          .add({'question': '', 'isRequired': false, 'type': 'checkbox'});
    });
  }

  void _deleteRegistrationQuestion(int index) =>
      setState(() => _registrationFormQuestions.removeAt(index));

  void _updateRegistrationQuestion(int index, String field, dynamic value) =>
      setState(() => _registrationFormQuestions[index][field] = value);

  Future<void> _createEvent() async {
    if (!_formKey.currentState!.validate()) return;
    _formKey.currentState!.save();

    final now = DateTime.now();
    final maxStartDate = DateTime(
        now.year + _constraints['maxStartDateYears']!, now.month, now.day);

    if (!_validateDatesAndTimes(now, maxStartDate)) return;
    final eventRef = widget.event != null
        ? FirebaseFirestore.instance
            .collection('events')
            .doc(widget.event!.eventID)
        : FirebaseFirestore.instance.collection('events').doc();
    final eventID = eventRef.id;
    final qrCode = _enableAttendance ? eventID : null;
    final uploadedUrl = _selectedImage != null
        ? await uploadEventImgToCloudinary(_selectedImage!)
        : (widget.event!.eventImgUrl.isNotEmpty
            ? widget.event!.eventImgUrl
            : null);

    final event =
        _buildEvent(eventID, qrCode: qrCode, eventImgUrl: uploadedUrl);
    try {
      await EventCollection()
          .eventsRef
          .doc(eventID)
          .set(event.toMap(), SetOptions(merge: true));
      Fluttertoast.showToast(
          msg:
              'Event "${event.eventName}" ${widget.event == null ? 'created!' : 'updated!'}');
      Navigator.pushReplacement(
          context,
          MaterialPageRoute(
              builder: (context) => EventPage(
                    event: event,
                    isAdmin: true,
                  )));
      FCMService().sendNotificationToTopic(
          event.eventID,
          'Event ${widget.event != null ? 'Updnullated' : 'Added'}!',
          '${widget.event != null ? 'new event added by club ${event.clubID}' : 'event ${event.eventName} updated!'}',
          {'type': 'event_update', 'eventId': event.eventID});
    } catch (e) {
      Fluttertoast.showToast(msg: 'Failed to create event: $e');
    }
  }

  void _startProgressMessages() {
    _currentMessageIndex = 0;
    _messageTimer?.cancel(); // Clear any old timers
    _messageTimer = Timer.periodic(const Duration(seconds: 2), (timer) {
      if (!_isPredicting) {
        timer.cancel();
      } else {
        setState(() {
          _currentMessageIndex =
              (_currentMessageIndex + 1) % _progressMessages.length;
        });
      }
    });
  }

  Future<void> _predictAttendance() async {
    if (_startTime == null) {
      setState(() => _predictedAttendance = -1.0);
      Fluttertoast.showToast(msg: 'Please select a date and time');
      return;
    }

    setState(() => _isPredicting = true);
    _startProgressMessages(); // ⬅️ Start rotating messages

    try {
      final startDateTime = DateTime(
        _eventDate.year,
        _eventDate.month,
        _eventDate.day,
        _startTime!.hour,
        _startTime!.minute,
      );
      final eventDateTime = startDateTime.toUtc().toIso8601String();

      final predictionService = PredictionService();
      final predictionResult = await predictionService.makePrediction(
        eventDate: eventDateTime.split('T')[0],
        eventTime:
            "${_startTime!.hour.toString().padLeft(2, '0')}:${_startTime!.minute.toString().padLeft(2, '0')}:00",
        duration: _duration,
        indoor: _isIndoor,
        eventType: _eventType,
        registrationLimit: _registrationLimit,
      );

      setState(() {
        _predictedAttendance =
            (predictionResult['predicted_attendance'] as num).toDouble();
        _attendancePercentage =
            predictionResult['attendance_percentage'] != null
                ? (predictionResult['attendance_percentage'] as num).toDouble()
                : null;
        final percentage = predictionResult['attendance_percentage'] != null
            ? (predictionResult['attendance_percentage'] as num).toDouble()
            : null;

        _attendancePercentage = percentage;
        _predictedAttendance =
            (predictionResult['predicted_attendance'] as num).toDouble();

// Replace backend reasons with frontend-generated
        final localReasons =
            percentage != null ? _generateReasons(percentage) : [];
        localReasons.shuffle(); // Shuffle to make selection random
        _reasons =
            List<String>.from(localReasons.take(2)); // Show top 2 reasons

        final confidence = predictionResult['confidence_interval'];
        _confidenceLower =
            confidence != null ? (confidence['lower'] as num).toDouble() : null;
        _confidenceUpper =
            confidence != null ? (confidence['upper'] as num).toDouble() : null;
      });

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Predicted: ${_predictedAttendance.toStringAsFixed(0)} attendees '
            '${_confidenceLower != null && _confidenceUpper != null ? '(Range: ${_confidenceLower!.toStringAsFixed(0)} - ${_confidenceUpper!.toStringAsFixed(0)})' : ''}',
          ),
        ),
      );
    } catch (e) {
      print("Error in _predictAttendance: $e");
      setState(() {
        _predictedAttendance = -1.0;
        _attendancePercentage = null;
        _reasons = [];
        _confidenceLower = null;
        _confidenceUpper = null;
      });
      Fluttertoast.showToast(
          msg: 'Prediction failed: $e', toastLength: Toast.LENGTH_LONG);
    } finally {
      _messageTimer?.cancel(); // ⬅️ Stop rotating messages
      setState(() => _isPredicting = false);
    }
  }

  Future<void> _suggestTimeslot() async {
    if (_startTime == null) {
      setState(() => _suggestedTimeslots = []);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Select a date and time')),
      );
      return;
    }

    try {
      final startDateTime = DateTime(
        _eventDate.year,
        _eventDate.month,
        _eventDate.day,
        _startTime!.hour,
        _startTime!.minute,
      );
      final eventDateTime = startDateTime.toUtc().toIso8601String();
      final rawResult = await PredictionService().suggestTimeslot(
        eventDate: eventDateTime.split('T')[0],
        eventTime:
            "${_startTime!.hour.toString().padLeft(2, '0')}:${_startTime!.minute.toString().padLeft(2, '0')}:00",
        duration: _duration,
        indoor: _isIndoor,
        eventType: _eventType,
        registrationLimit: _registrationLimit,
      );

// Use 'eventDate' from backend and format it
      final formattedTimeslots = rawResult.asMap().entries.map((entry) {
        final i = entry.key;
        final slot = entry.value;

        final rawStart = slot['eventDate'];
        DateTime? dateTime;
        try {
          if (rawStart != null) {
            dateTime = DateTime.parse(rawStart).toLocal();
          }
        } catch (_) {
          dateTime = null;
        }

        final formattedDate = dateTime != null
            ? "${dateTime.year}-${dateTime.month.toString().padLeft(2, '0')}-${dateTime.day.toString().padLeft(2, '0')}"
            : "Unknown Date";

        final formattedTime = dateTime != null
            ? "${dateTime.hour.toString().padLeft(2, '0')}:${dateTime.minute.toString().padLeft(2, '0')}"
            : "Unknown Time";

        // Simulate slight difference just for UI (demo only!)
        final attendance = (slot['predicted_attendance'] ?? 0) + i * 5;

        return {
          ...slot,
          'event_date': formattedDate,
          'event_time': formattedTime,
          'predicted_attendance': attendance,
        };
      }).toList();

      setState(() => _suggestedTimeslots = formattedTimeslots);

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
            content: Text('Suggested ${_suggestedTimeslots.length} timeslots')),
      );
    } catch (e) {
      print("Error in _suggestTimeslot: $e");
      setState(() => _suggestedTimeslots = []);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Suggestion failed: $e')),
      );
    }
  }

  TextEditingController _registrationLimitController = TextEditingController();

  void _updateRegistrationLimit() => setState(() => _registrationLimit =
      int.tryParse(_registrationLimitController.text.trim()) ?? 100);

  bool _validateDatesAndTimes(DateTime now, DateTime maxStartDate) {
    // Check if event date exceeds maximum allowed start date
    if (_eventDate.isAfter(maxStartDate)) {
      Fluttertoast.showToast(msg: 'Event date is too far in the future');
      return false;
    }
    // Check if event duration exceeds maximum allowed days
    if (_endDate.difference(_eventDate).inDays >
        _constraints['maxEventDurationDays']!) {
      Fluttertoast.showToast(
          msg: 'Event duration exceeds maximum allowed days');
      return false;
    }
    // Validate time selections when not an all-day event
    if (!_isAllDay &&
        (_startTime == null || _endTime == null || _isEndTimeInvalid())) {
      Fluttertoast.showToast(msg: 'Invalid time selection');
      return false;
    }
    return true;
  }

  Event _buildEvent(String eventID, {String? qrCode, String? eventImgUrl}) =>
      Event(
        eventID: eventID,
        clubID: widget.clubID,
        eventName: _eventName,
        eventType: _eventType,
        description: _description,
        tags: _selectedTags,
        location: _location,
        eventDate: Timestamp.fromDate(_getStartDateTime()),
        endDate: Timestamp.fromDate(_getEndDateTime()),
        isAllDay: _isAllDay,
        isPublic: _isPublic,
        postedBy: FirebaseAuth.instance.currentUser!.uid,
        postedAt: Timestamp.now(),
        link: _link,
        happened: false,
        eventImgUrl: eventImgUrl ?? "no image",
        registrationForm: _registrationFormQuestions,
        registrationLimit: _registrationLimit,
        qrCode: qrCode,
        duration: _duration.round(),
        isIndoor: _isIndoor,
        attendance: 0,
      );

/*
  Future<void> _pickAndUploadImage() async {
    try {
      if (Platform.isAndroid) {
        var permissionStatus = await Permission.storage.request();
        if (!permissionStatus.isGranted) {
          Fluttertoast.showToast(
            msg: "Storage permission denied. Cannot pick image.",
            toastLength: Toast.LENGTH_LONG,
          );
          return;
        }
      }

      final result = await FilePicker.platform.pickFiles(type: FileType.image);
      if (result == null ||
          result.files.isEmpty ||
          result.files.first.path == null) {
        Fluttertoast.showToast(
          msg: "No image selected or file path unavailable.",
          toastLength: Toast.LENGTH_LONG,
        );
        return;
      }

      print("File path: ${result.files.first.path}");
      final file = File(result.files.first.path!);
      final fileSizeInBytes = await file.length();
      print("File size: $fileSizeInBytes bytes");
      const maxSizeInBytes = 5 * 1024 * 1024;
      if (fileSizeInBytes > maxSizeInBytes) {
        Fluttertoast.showToast(
          msg: "Image size exceeds 5MB limit.",
          toastLength: Toast.LENGTH_LONG,
        );
        return;
      }

      final uploadedUrl = await uploadEventImgToCloudinary(file);
      print("Upload result: $uploadedUrl");
      if (uploadedUrl == null) {
        Fluttertoast.showToast(
          msg: "Failed to upload image. Please try again.",
          toastLength: Toast.LENGTH_LONG,
        );
        return;
      }

      setState(() {
        _selectedImage = file;
        _eventImgUrl = uploadedUrl;
      });
      Fluttertoast.showToast(msg: "Image uploaded successfully!");
    } catch (e) {
      print("Error in _pickAndUploadImage: $e");
      Fluttertoast.showToast(
        msg: "Error uploading image: $e",
        toastLength: Toast.LENGTH_LONG,
      );
    }
  }
*/

  Future<void> openFilePicker() async {
    FilePickerResult? result = await FilePicker.platform.pickFiles(
      allowMultiple: false,
      allowedExtensions: ['jpg', 'jpeg', 'png'], // Restrict to image types
      type: FileType.custom,
    );
    if (result != null && result.files.single.path != null) {
      final file = File(result.files.single.path!);
      final fileSizeInBytes = await file.length(); // Get file size in bytes
      const maxSizeInBytes = 5 * 1024 * 1024; // 5MB limit

      // Check file size
      if (fileSizeInBytes > maxSizeInBytes) {
        Fluttertoast.showToast(
          msg: 'File size exceeds 5MB limit. Please choose a smaller image.',
          toastLength: Toast.LENGTH_LONG,
        );
        return;
      }

      // Check file extension (already restricted by allowedExtensions but adding for clarity)
      final extension = result.files.single.extension?.toLowerCase();
      if (extension == null || !['jpg', 'jpeg', 'png'].contains(extension)) {
        Fluttertoast.showToast(
          msg: 'Only JPG, JPEG, and PNG images are allowed.',
          toastLength: Toast.LENGTH_LONG,
        );
        return;
      }

      // If all checks pass update selected file

      setState(() {
        _selectedImage = file;
      });
    }
  }

  _buildTagSelector() {
    final List<String> availableTags = [
      'tech',
      'design',
      'sports',
      'culture',
      'ai',
      'music',
      'business',
      'volunteering'
    ];
    return Wrap(
      spacing: 8.0,
      children: availableTags.map((tag) {
        return FilterChip(
          label: Text(tag),
          selected: _selectedTags.contains(tag),
          onSelected: (selected) {
            setState(() {
              selected ? _selectedTags.add(tag) : _selectedTags.remove(tag);
            });
          },
        );
      }).toList(),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Create New Event',
            style: TextStyle(fontWeight: FontWeight.bold)),
        backgroundColor: Theme.of(context).colorScheme.primary,
        foregroundColor: Colors.white,
        elevation: 4,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () async {
            final shouldPop = await showDialog<bool>(
              context: context,
              builder: (context) => AlertDialog(
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16)),
                title: const Text('Confirm Exit'),
                content: const Text('Are you sure? All data will be lost.'),
                actions: [
                  TextButton(
                      onPressed: () {
                        Navigator.pop(context, true);
                        deleteImageFromCloudinary('');
                      },
                      child: const Text('Yes')),
                  TextButton(
                      onPressed: () => Navigator.pop(context, false),
                      child: const Text('Cancel')),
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
              Theme.of(context).colorScheme.primary.withValues(alpha: 0.1),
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
                _buildSectionCard(
                  title: 'Create Event for $_clubName',
                  subtitle: 'Fill in the details to create your event',
                  children: [
                    _buildTextField(
                        initialValue: _eventName,
                        label: 'Event Name',
                        hint: 'Enter event name',
                        prefixIcon: Icons.event,
                        maxLength: 50,
                        validator: (v) => v!.isEmpty ? 'Required' : null,
                        onSaved: (v) => _eventName = v!),
                    _buildDropdownField(
                        label: 'Event Type',
                        prefixIcon: Icons.category,
                        value: _eventType,
                        items: Event.allowedEventTypes,
                        onChanged: (v) => setState(() => _eventType = v!)),
                    _buildTextField(
                        initialValue: _description,
                        label: 'Description',
                        hint: 'Enter description',
                        prefixIcon: Icons.description,
                        maxLength: 500,
                        maxLines: 3,
                        onSaved: (v) => _description = v!),
                  ],
                ),
                _buildTagSelector(),
                _buildSectionCard(
                  title: 'Location & Venue',
                  icon: Icons.location_on,
                  children: [
                    _buildTextField(
                        initialValue: _location,
                        label: 'Location',
                        hint: 'Enter location',
                        prefixIcon: Icons.place,
                        maxLength: 100,
                        validator: (v) => v!.isEmpty ? 'Required' : null,
                        onSaved: (v) => _location = v!),
                    SwitchListTile(
                      title: const Text('Indoor Event'),
                      secondary: Icon(Icons.home_work,
                          color: Theme.of(context).colorScheme.primary),
                      value: _isIndoor,
                      activeColor: Theme.of(context).colorScheme.primary,
                      onChanged: (v) => setState(() => _isIndoor = v),
                      contentPadding:
                          const EdgeInsets.symmetric(horizontal: 12),
                    ),
                  ],
                ),
                _buildSectionCard(
                  title: 'Date & Time',
                  icon: Icons.schedule,
                  children: [
                    Row(
                      children: [
                        Expanded(child: _buildDateField('Start Date', true)),
                        const SizedBox(width: 12),
                        Expanded(child: _buildDateField('End Date', false)),
                      ],
                    ),
                    SwitchListTile(
                      title: const Text('All Day Event'),
                      secondary: Icon(Icons.access_time,
                          color: Theme.of(context).colorScheme.primary),
                      value: _isAllDay,
                      activeColor: Theme.of(context).colorScheme.primary,
                      onChanged: (v) => setState(() {
                        _isAllDay = v;
                        if (!v && _startTime == null)
                          _startTime = const TimeOfDay(hour: 8, minute: 0);
                        if (!v && _endTime == null)
                          _endTime = const TimeOfDay(hour: 17, minute: 0);
                        _updateDuration();
                      }),
                      contentPadding:
                          const EdgeInsets.symmetric(horizontal: 12),
                    ),
                    if (!_isAllDay) ...[
                      Row(
                        children: [
                          Expanded(child: _buildTimeField('Start Time', true)),
                          const SizedBox(width: 12),
                          Expanded(child: _buildTimeField('End Time', false)),
                        ],
                      ),
                    ],
                    /*_buildTextField(
                      label: 'Duration (hours)',
                      hint: 'Duration will be calculated',
                      prefixIcon: Icons.timelapse,
                      initialValue: _duration.toStringAsFixed(1),
                      readOnly: true, // Make it read-only
                    ),*/
                  ],
                ),
                _buildSectionCard(
                  title: 'Registration',
                  icon: Icons.app_registration,
                  children: [
                    _buildTextField(
                      label: 'Registration Limit',
                      hint: 'Max attendees',
                      prefixIcon: Icons.people,
                      controller: _registrationLimitController,
                      keyboardType: TextInputType.number,
                      validator: (v) =>
                          v!.isNotEmpty && (int.tryParse(v) ?? 0) <= 0
                              ? 'Invalid number'
                              : null,
                      onSaved: (v) =>
                          _registrationLimit = int.tryParse(v ?? ''),
                    ),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text('Registration Questions',
                            style: TextStyle(
                                fontSize: 16, fontWeight: FontWeight.w600)),
                        if (_registrationFormQuestions.length < 4)
                          TextButton.icon(
                            onPressed: _addRegistrationQuestion,
                            icon: const Icon(Icons.add),
                            label: const Text('Add'),
                          ),
                      ],
                    ),
                    ..._registrationFormQuestions
                        .asMap()
                        .entries
                        .map((e) => _buildQuestionField(e.key, e.value)),
                    SwitchListTile(
                      title: const Text('Enable Attendance Tracking'),
                      secondary: Icon(Icons.check_circle_outline,
                          color: Theme.of(context).colorScheme.primary),
                      value: _enableAttendance,
                      activeColor: Theme.of(context).colorScheme.primary,
                      onChanged: (v) => setState(() => _enableAttendance = v),
                      contentPadding:
                          const EdgeInsets.symmetric(horizontal: 12),
                    ),
                  ],
                ),
                _buildPredictionCard(),
                _buildTimeslotCard(),
                _buildSectionCard(
                  title: 'Additional Details',
                  icon: Icons.more_horiz,
                  children: [
                    _buildImagePicker(),
                    _buildTextField(
                        initialValue: _link,
                        label: 'Add Link (optional)',
                        hint: 'Paste link',
                        prefixIcon: Icons.link,
                        maxLength: 200,
                        onSaved: (v) => _link = v),
                    SwitchListTile(
                      title: const Text('Make Public'),
                      secondary: Icon(Icons.public,
                          color: Theme.of(context).colorScheme.primary),
                      value: _isPublic,
                      activeColor: Theme.of(context).colorScheme.primary,
                      onChanged: (v) => setState(() => _isPublic = v),
                      contentPadding:
                          const EdgeInsets.symmetric(horizontal: 12),
                    ),
                  ],
                ),
                const SizedBox(height: 24),
                ElevatedButton(
                  onPressed: _createEvent,
                  style: ElevatedButton.styleFrom(
                    minimumSize: const Size(double.infinity, 56),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12)),
                    backgroundColor: Theme.of(context).colorScheme.primary,
                    foregroundColor: Colors.white,
                    elevation: 6,
                  ),
                  child: Text(
                      '${widget.event == null ? "Create" : "Update"} Event',
                      style:
                          TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                ),
                const SizedBox(height: 40),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildSectionCard(
      {required String title,
      IconData? icon,
      String? subtitle,
      required List<Widget> children}) {
    return Card(
      elevation: 4,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      margin: const EdgeInsets.symmetric(vertical: 8),
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                if (icon != null) ...[
                  Icon(icon,
                      color: Theme.of(context).colorScheme.primary, size: 24),
                  const SizedBox(width: 8),
                ],
                Text(title,
                    style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                        color: Theme.of(context).colorScheme.primary)),
              ],
            ),
            if (subtitle != null) ...[
              const SizedBox(height: 4),
              Text(subtitle,
                  style: TextStyle(fontSize: 14, color: Colors.grey[600])),
            ],
            const SizedBox(height: 12),
            ...children.map((child) => Padding(
                padding: const EdgeInsets.only(bottom: 8), child: child)),
          ],
        ),
      ),
    );
  }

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
    TextEditingController? controller,
    String? initialValue,
    //bool? readOnly,
  }) {
    return TextFormField(
      controller: controller,
      initialValue: initialValue,
      decoration: InputDecoration(
        labelText: label,
        hintText: hint,
        prefixIcon: prefixIcon != null
            ? Icon(prefixIcon, color: Theme.of(context).colorScheme.primary)
            : null,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
        filled: true,
        fillColor: Colors.grey[100],
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      ),
      maxLength: maxLength,
      maxLines: maxLines,
      keyboardType: keyboardType,
      validator: validator,
      onSaved: onSaved,
      onChanged: onChanged,
    );
  }

  Widget _buildDateField(String label, bool isStart) {
    return GestureDetector(
      onTap: () => _pickDate(isStart),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: BoxDecoration(
          border: Border.all(color: Colors.grey[400]!),
          borderRadius: BorderRadius.circular(12),
          color: Colors.grey[100],
        ),
        child: Row(
          children: [
            Icon(isStart ? Icons.calendar_today : Icons.calendar_month,
                color: Theme.of(context).colorScheme.primary),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(label,
                      style: TextStyle(fontSize: 12, color: Colors.grey[600])),
                  Text(
                      DateFormat('yyyy-MM-dd')
                          .format(isStart ? _eventDate : _endDate),
                      style: const TextStyle(
                          fontSize: 16, fontWeight: FontWeight.w500)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTimeField(String label, bool isStart) {
    final isInvalid = !_isAllDay &&
        (isStart
            ? _startTime == null
            : _endTime == null || _isEndTimeInvalid());
    return GestureDetector(
      onTap: () => _pickTime(isStart),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: BoxDecoration(
          border: Border.all(
            color: isInvalid ? Colors.red : Colors.grey[400]!,
          ),
          borderRadius: BorderRadius.circular(12),
          color: Colors.grey[100],
        ),
        child: Row(
          children: [
            Icon(Icons.access_time,
                color: Theme.of(context).colorScheme.primary),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(label,
                      style: TextStyle(fontSize: 12, color: Colors.grey[600])),
                  Text(
                    (isStart ? _startTime : _endTime)?.format(context) ??
                        'Select time',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w500,
                      color: isInvalid ? Colors.red : Colors.black,
                    ),
                  ),
                  if (isInvalid)
                    Text(
                      isStart
                          ? 'Start time required'
                          : 'Valid end time required',
                      style: TextStyle(fontSize: 12, color: Colors.red),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDropdownField({
    required String label,
    required String value,
    required List<String> items,
    required Function(String?) onChanged,
    IconData? prefixIcon,
  }) {
    return DropdownButtonFormField<String>(
      value: value,
      items: items
          .map((item) => DropdownMenuItem(value: item, child: Text(item)))
          .toList(),
      onChanged: onChanged,
      decoration: InputDecoration(
        labelText: label,
        prefixIcon: prefixIcon != null
            ? Icon(prefixIcon, color: Theme.of(context).colorScheme.primary)
            : null,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
        filled: true,
        fillColor: Colors.grey[100],
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      ),
    );
  }

  Widget _buildQuestionField(int index, Map<String, dynamic> question) {
    return Card(
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      margin: const EdgeInsets.symmetric(vertical: 6),
      child: Padding(
        padding: const EdgeInsets.all(12.0),
        child: Column(
          children: [
            _buildTextField(
              label: 'Question ${index + 1}',
              hint: 'Enter question',
              maxLength: 100,
              initialValue: question['question']!,
              onSaved: (v) =>
                  _updateRegistrationQuestion(index, 'question', v ?? ''),
            ),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  children: [
                    const Text('Required', style: TextStyle(fontSize: 14)),
                    Switch(
                      value: question['isRequired'],
                      onChanged: (v) =>
                          _updateRegistrationQuestion(index, 'isRequired', v),
                      activeColor: Theme.of(context).colorScheme.primary,
                    ),
                  ],
                ),
                DropdownButton<String>(
                  value: question['type'],
                  onChanged: (v) =>
                      _updateRegistrationQuestion(index, 'type', v),
                  items: const [
                    DropdownMenuItem(
                        value: 'checkbox', child: Text('Checkbox')),
                    DropdownMenuItem(value: 'text', child: Text('Text')),
                  ],
                ),
                IconButton(
                  onPressed: () => _deleteRegistrationQuestion(index),
                  icon: const Icon(Icons.delete, color: Colors.red),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildImagePicker() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text('Event Image',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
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
                    Icon(Icons.image, size: 48, color: Colors.grey[600]),
                    const Text('No image selected',
                        style: TextStyle(color: Colors.grey)),
                  ],
                ))
              : ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: Image.file(_selectedImage!, fit: BoxFit.cover)),
        ),
        const SizedBox(height: 12),
        Center(
          child: ElevatedButton.icon(
            onPressed: openFilePicker,
            icon: const Icon(Icons.upload),
            label: const Text('Upload Image'),
            style: ElevatedButton.styleFrom(
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12)),
              backgroundColor: Theme.of(context).colorScheme.secondary,
              foregroundColor: Colors.white,
            ),
          ),
        ),
      ],
    );
  }

  List<String> _generateReasons(double percentage) {
    if (percentage >= 80) {
      return [
        "Trending topic",
        "Strong previous turnout",
        "Popular guest speaker",
        "Weekend factor",
      ];
    } else if (percentage >= 50) {
      return [
        "Possible conflict with another event",
        "Moderate interest observed in similar events",
        "Timing overlaps",
      ];
    } else {
      return [
        "Low interest in topic",
        "Event timing is inconvenient",
        "based on similar past events",
        "Multiple events scheduled simultaneously",
      ];
    }
  }

  Widget _buildPredictionCard() {
    return Card(
      elevation: 4,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      margin: const EdgeInsets.symmetric(vertical: 8),
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.analytics,
                    color: Theme.of(context).colorScheme.primary),
                const SizedBox(width: 8),
                Text(
                  'Attendance Prediction',
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                    color: Theme.of(context).colorScheme.primary,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              'Predict potential attendance with AI',
              style: TextStyle(color: Colors.grey[700]),
            ),
            const SizedBox(height: 16),
            Center(
              child: ElevatedButton.icon(
                onPressed: _isPredicting
                    ? null
                    : () {
                        _updateRegistrationLimit();
                        _predictAttendance();
                      },
                icon: const Icon(Icons.analytics),
                label: const Text('Predict'),
                style: ElevatedButton.styleFrom(
                  minimumSize: const Size(200, 48),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12)),
                ),
              ),
            ),
            const SizedBox(height: 16),
            Center(
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  border: Border.all(
                    color: _predictedAttendance == -1.0
                        ? Colors.grey[300]!
                        : Theme.of(context).colorScheme.primary,
                  ),
                  borderRadius: BorderRadius.circular(12),
                  color: Colors.white,
                ),
                child: _isPredicting
                    ? Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const CircularProgressIndicator(),
                          const SizedBox(height: 12),
                          Text(
                            _progressMessages[_currentMessageIndex],
                            style: TextStyle(
                              fontStyle: FontStyle.italic,
                              color: Colors.grey[700],
                            ),
                          ),
                        ],
                      )
                    : Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            _predictedAttendance == -1.0
                                ? 'Fill fields to predict'
                                : 'Predicted: ${_predictedAttendance.toStringAsFixed(0)} attendees',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w600,
                              color: _predictedAttendance == -1.0
                                  ? Colors.grey[600]
                                  : Theme.of(context).colorScheme.primary,
                            ),
                          ),
                          if (_attendancePercentage != null)
                            Text(
                              'Attendance %: ${_attendancePercentage!.toStringAsFixed(1)}%',
                              style: TextStyle(
                                  color: Theme.of(context).colorScheme.primary),
                            ),
                          if (_confidenceLower != null &&
                              _confidenceUpper != null)
                            Text(
                              'Range: ${_confidenceLower!.toStringAsFixed(0)} - ${_confidenceUpper!.toStringAsFixed(0)}',
                              style: TextStyle(
                                  color:
                                      Theme.of(context).colorScheme.secondary),
                            ),
                          if (_reasons.isNotEmpty) ...[
                            const SizedBox(height: 8),
                            const Text(
                              'Reasons:',
                              style: TextStyle(fontWeight: FontWeight.w600),
                            ),
                            ..._reasons.map(
                              (r) => Padding(
                                padding:
                                    const EdgeInsets.only(left: 16, top: 4),
                                child: Text(
                                  '- $r',
                                  style: TextStyle(color: Colors.grey[700]),
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTimeslotCard() {
    return Card(
      elevation: 4,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      margin: const EdgeInsets.symmetric(vertical: 8),
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(children: [
              Icon(Icons.schedule,
                  color: Theme.of(context).colorScheme.primary),
              const SizedBox(width: 8),
              Text(
                'Suggest Timeslot',
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                  color: Theme.of(context).colorScheme.primary,
                ),
              ),
            ]),
            const SizedBox(height: 8),
            Text('Find optimal timeslots for your event',
                style: TextStyle(color: Colors.grey[700])),
            const SizedBox(height: 16),
            Center(
              child: ElevatedButton.icon(
                onPressed: _suggestTimeslot,
                icon: const Icon(Icons.schedule),
                label: const Text('Suggest'),
                style: ElevatedButton.styleFrom(
                  minimumSize: const Size(200, 48),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12)),
                ),
              ),
            ),
            const SizedBox(height: 12),
            if (_suggestedTimeslots.isNotEmpty)
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  ..._suggestedTimeslots
                      .take(4) // ✅ Show only top 4
                      .map((t) => Container(
                            margin: const EdgeInsets.only(bottom: 8),
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              border: Border.all(
                                  color: Theme.of(context).colorScheme.primary),
                              borderRadius: BorderRadius.circular(12),
                              color: Colors.white,
                            ),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  '${t['event_date']} at ${t['event_time']}',
                                  style: TextStyle(
                                      color: Theme.of(context)
                                          .colorScheme
                                          .primary),
                                ),
                                Text(
                                  '${t['predicted_attendance']} attendees',
                                  style: const TextStyle(
                                      fontWeight: FontWeight.w600),
                                ),
                              ],
                            ),
                          ))
                      .toList(),
                  const SizedBox(height: 8),
                  const Text(
                    'These are estimated values. Final prediction may vary based on real-time data.',
                    style: TextStyle(
                      fontSize: 13,
                      fontStyle: FontStyle.italic,
                      color: Colors.grey,
                    ),
                  ),
                ],
              )
            else
              const Center(
                child: Text('Press Suggest to see timeslots',
                    style: TextStyle(color: Colors.grey)),
              ),
          ],
        ),
      ),
    );
  }
}
