import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:fluttertoast/fluttertoast.dart';
import 'package:uni_hub/components/event.dart';

class QrScannerScreen extends StatefulWidget {
  final String eventId;
  final VoidCallback onAttendanceMarked;

  const QrScannerScreen({
    Key? key,
    required this.eventId,
    required this.onAttendanceMarked,
  }) : super(key: key);

  @override
  State<QrScannerScreen> createState() => _QrScannerScreenState();
}

class _QrScannerScreenState extends State<QrScannerScreen> {
  MobileScannerController cameraController = MobileScannerController(
    detectionSpeed: DetectionSpeed.normal,
    facing: CameraFacing.back,
    torchEnabled: false,
  );

  bool _isProcessing = false;

  @override
  void dispose() {
    cameraController.dispose();
    super.dispose();
  }

  Future<void> _recordAttendance() async {
    try {
      final userId = FirebaseAuth.instance.currentUser!.uid;
      final docRef = FirebaseFirestore.instance
          .collection('events')
          .doc(widget.eventId)
          .collection('registeredUsers')
          .doc(userId);

      final doc = await docRef.get();
      if (!doc.exists) {
        Fluttertoast.showToast(msg: 'You are not registered for this event');
        return;
      }

      // Check if the user has already been marked as attended
      final data = doc.data() as Map<String, dynamic>;
      if (data['attended'] == true) {
        Fluttertoast.showToast(msg: 'Attendance already recorded for this event');
        return;
      }

      // Mark the user as attended
      await docRef.update({
        'attended': true,
        'attendedAt': FieldValue.serverTimestamp(),
      });

      // Increment the attendance count in the event document
      final eventCollection = EventCollection();
      await eventCollection.incrementAttendance(widget.eventId);

      Fluttertoast.showToast(msg: 'Attendance recorded successfully');
    } catch (e) {
      Fluttertoast.showToast(msg: 'Failed to mark attendance: $e');
    }
  }
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Scan QR Code'),
        actions: [
          IconButton(
            icon: const Icon(Icons.flash_on),
            onPressed: () => cameraController.toggleTorch(),
          ),
        ],
      ),
      body: MobileScanner(
        controller: cameraController,
        onDetect: (BarcodeCapture capture) async {
          if (_isProcessing) return;
          _isProcessing = true;

          final List<Barcode> barcodes = capture.barcodes;
          for (final barcode in barcodes) {
            final String? scanResult = barcode.rawValue;
            if (scanResult == widget.eventId) {
              await _recordAttendance();
              widget.onAttendanceMarked();
              Navigator.pop(context);
            } else {
              Fluttertoast.showToast(msg: 'Invalid QR code for this event');
            }
            break; // Process only the first QR code
          }

          _isProcessing = false;
        },
      ),
    );
  }
}