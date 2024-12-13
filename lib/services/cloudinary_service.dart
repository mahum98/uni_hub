import 'dart:convert';
import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import "package:http/http.dart" as http;

Future<String?> uploadToCloudinary(File file) async {
  try {
    final cloudName = dotenv.env['CLOUDINARY_CLOUD_NAME'] ?? '';
    if (cloudName.isEmpty) {
      throw Exception("Cloudinary Cloud Name is missing. Check .env file.");
    }

    final uri = Uri.parse("https://api.cloudinary.com/v1_1/$cloudName/image/upload");
    final request = http.MultipartRequest("POST", uri);

    request.files.add(http.MultipartFile.fromBytes(
      'file',
      await file.readAsBytes(),
      filename: file.path.split('/').last,
    ));
    request.fields['upload_preset'] = "preset1";
    request.fields['resource_type'] = "image";

    final response = await request.send();
    if (response.statusCode == 200) {
      final jsonResponse = jsonDecode(await response.stream.bytesToString());
      return jsonResponse['secure_url'];
    } else {
      throw Exception("Failed to upload image. Status: ${response.statusCode}");
    }
  } catch (e) {
    print("Error during Cloudinary upload: $e");
    return null;
  }
}
