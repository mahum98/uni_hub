import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:firebase_storage/firebase_storage.dart';

Future<String?> generateAndUploadQrCode(String eventId) async {
  try {
    // Generate QR code
    final qrValidationResult = QrValidator.validate(
      data: eventId, // Use eventID as the QR code data
      version: QrVersions.auto,
      errorCorrectionLevel: QrErrorCorrectLevel.L,
    );
    final qrCode = qrValidationResult.qrCode;
    final painter = QrPainter.withQr(
      qr: qrCode!,
      dataModuleStyle: const QrDataModuleStyle(color: Colors.black),
      eyeStyle: const QrEyeStyle(color: Colors.black),
    );
    final picData = await painter.toImageData(200); // 200x200 px
    final qrImage = picData!.buffer.asUint8List();

    // Upload to Firebase Storage
    final storageRef =
    FirebaseStorage.instance.ref().child('qr_codes/$eventId.png');
    await storageRef.putData(qrImage, SettableMetadata(contentType: 'image/png'));
    final qrCodeUrl = await storageRef.getDownloadURL();

    return qrCodeUrl;
  } catch (e) {
    print('Error generating/uploading QR code: $e');
    return null;
  }
}