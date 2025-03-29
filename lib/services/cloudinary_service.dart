import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import "package:http/http.dart" as http;

Future<String?> uploadClubImgToCloudinary(File file) async {
  try {
    final cloudName = dotenv.env['CLOUDINARY_CLOUD_NAME'] ?? '';
    if (cloudName.isEmpty) {
      throw Exception("Cloudinary Cloud Name is missing. Check .env file.");
    }

    final uri =
        Uri.parse("https://api.cloudinary.com/v1_1/$cloudName/image/upload");
    final request = http.MultipartRequest("POST", uri);

    request.files.add(http.MultipartFile.fromBytes(
      'file',
      await file.readAsBytes(),
      filename: file.path.split('/').last,
    ));
    request.fields['upload_preset'] = "preset1";
    request.fields['resource_type'] = "image";
    request.fields['folder'] = "uni_hub/clubs"; // Specify folder in Cloudinary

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

Future<String?> uploadEventImgToCloudinary(File file) async {
  try {
    final cloudName = dotenv.env['CLOUDINARY_CLOUD_NAME'] ?? '';
    if (cloudName.isEmpty) {
      throw Exception("Cloudinary Cloud Name is missing. Check .env file.");
    }

    final uri =
        Uri.parse("https://api.cloudinary.com/v1_1/$cloudName/image/upload");
    final request = http.MultipartRequest("POST", uri);

    request.files.add(http.MultipartFile.fromBytes(
      'file',
      await file.readAsBytes(),
      filename: file.path.split('/').last,
    ));
    request.fields['upload_preset'] = "preset1";
    request.fields['resource_type'] = "image";
    request.fields['folder'] = "uni_hub/events"; // Specify folder in Cloudinary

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

Future<void> deleteImageFromCloudinary(String imageUrl) async {
  try {
    final cloudName = dotenv.env['CLOUDINARY_CLOUD_NAME'] ?? '';
    final apiKey = dotenv.env['CLOUDINARY_API_KEY'] ?? '';
    final apiSecret = dotenv.env['CLOUDINARY_API_SECRET'] ?? '';

    if (cloudName.isEmpty || apiKey.isEmpty || apiSecret.isEmpty) {
      throw Exception("Cloudinary credentials are missing. Check .env file.");
    }

    // Extract the public_id from the image URL
    // Example URL: https://res.cloudinary.com/<cloud_name>/image/upload/v1234567890/uni_hub/clubs/filename.jpg
    final urlParts = imageUrl.split('/');
    final publicIdWithExtension = urlParts[urlParts.length - 1]; // filename.jpg
    final publicId = urlParts
        .sublist(urlParts.indexOf('uni_hub'))
        .join('/')
        .split('.')
        .first; // uni_hub/clubs/filename

    // Generate the signature for authentication
    final timestamp =
        (DateTime.now().millisecondsSinceEpoch ~/ 1000).toString();
    final stringToSign = "public_id=$publicId&timestamp=$timestamp$apiSecret";
    final signature = sha1.convert(utf8.encode(stringToSign)).toString();

    final uri =
        Uri.parse("https://api.cloudinary.com/v1_1/$cloudName/image/destroy");
    final response = await http.post(
      uri,
      headers: {
        'Content-Type': 'application/json',
      },
      body: jsonEncode({
        'public_id': publicId,
        'api_key': apiKey,
        'timestamp': timestamp,
        'signature': signature,
      }),
    );

    if (response.statusCode == 200) {
      final jsonResponse = jsonDecode(response.body);
      if (jsonResponse['result'] == 'ok') {
        return;
      } else {
        throw Exception("Failed to delete image: ${jsonResponse['result']}");
      }
    } else {
      throw Exception("Failed to delete image. Status: ${response.statusCode}");
    }
  } catch (e) {
    print("Error during Cloudinary deletion: $e");
    throw Exception("Error deleting image from Cloudinary: $e");
  }
}
