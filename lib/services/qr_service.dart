import 'dart:typed_data';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:fluttertoast/fluttertoast.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:firebase_storage/firebase_storage.dart';

import 'package:qr_flutter/qr_flutter.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:qr_flutter/qr_flutter.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'dart:typed_data';

Future<String?> generateAndUploadQrCode(String eventID) async {
  try {
    print('Generating QR code for eventID: $eventID');

    // Check if user is logged in
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      print('User not logged in');
      Fluttertoast.showToast(msg: 'You must be logged in to generate QR code');
      return null;
    }

    // Generate QR code image
    final qrValidationResult = QrValidator.validate(
      data: eventID,
      version: QrVersions.auto,
      errorCorrectionLevel: QrErrorCorrectLevel.L,
    );
    if (qrValidationResult.status != QrValidationStatus.valid) {
      print('QR validation failed: ${qrValidationResult.status}');
      Fluttertoast.showToast(msg: 'Failed to validate QR code');
      return null;
    }

    final qrCode = qrValidationResult.qrCode;
    final painter = QrPainter.withQr(
      qr: qrCode!,
      dataModuleStyle: const QrDataModuleStyle(color: Colors.black),
      eyeStyle: const QrEyeStyle(color: Colors.black),
    );
    final picData = await painter.toImageData(200);
    if (picData == null) {
      print('Failed to generate QR image data');
      Fluttertoast.showToast(msg: 'Failed to generate QR image');
      return null;
    }
    final qrImage = picData.buffer.asUint8List();

    // Upload to Firebase Storage
    final storageRef = FirebaseStorage.instance
        .ref()
        .child('qr_codes/$eventID.png');
    print('Uploading QR code to storage: ${storageRef.fullPath}');
    final uploadTask = storageRef.putData(qrImage);
    await uploadTask.whenComplete(() => print('Upload completed'));
    if (uploadTask.snapshot.state != TaskState.success) {
      print('Upload failed: ${uploadTask.snapshot.state}');
      Fluttertoast.showToast(msg: 'Failed to upload QR code to storage');
      return null;
    }

    final downloadURL = await storageRef.getDownloadURL();
    print('QR code uploaded successfully, URL: $downloadURL');
    return downloadURL;
  } catch (e) {
    print('Error in generateAndUploadQrCode: $e');
    Fluttertoast.showToast(msg: 'QR code generation error: $e');
    return null;
  }
}