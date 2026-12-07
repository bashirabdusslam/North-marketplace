import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';

/// Uploads a photo to Cloudinary with an *unsigned* upload preset (free plan).
/// Create it in Cloudinary › Settings › Upload › Upload presets › Add, Signing mode: Unsigned.
Future<String?> pickAndUploadImage({required String cloudName, required String preset}) async {
  final f = await ImagePicker().pickImage(source: ImageSource.gallery, maxWidth: 1600, imageQuality: 82);
  if (f == null) return null;
  final req = http.MultipartRequest('POST', Uri.parse('https://api.cloudinary.com/v1_1/$cloudName/image/upload'))
    ..fields['upload_preset'] = preset
    ..fields['folder'] = 'north-marketplace/products'
    ..files.add(http.MultipartFile.fromBytes('file', await f.readAsBytes(), filename: f.name));
  final res = await http.Response.fromStream(await req.send());
  if (res.statusCode != 200) throw Exception('Upload failed (${res.statusCode}): ${res.body}');
  return (jsonDecode(res.body) as Map)['secure_url'] as String;
}
