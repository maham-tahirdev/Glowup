import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter_image_compress/flutter_image_compress.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';
import '../../core/config/cloudinary_config.dart';

class MediaUploadException implements Exception {
  const MediaUploadException(this.message);
  final String message;
  @override
  String toString() => message;
}

final mediaRepositoryProvider = Provider<MediaRepository>((ref) {
  return MediaRepository(ImagePicker());
});

/// Unsigned Cloudinary image picker, compressor, and uploader.
class MediaRepository {
  MediaRepository(this._picker);

  final ImagePicker _picker;

  Future<String?> pickCompressAndUpload({
    required ImageSource source,
    required String folder,
    void Function(double progress)? onProgress,
  }) async {
    final picked = await _picker.pickImage(
      source: source,
      maxWidth: 1600,
      maxHeight: 1600,
      imageQuality: 85,
    );
    if (picked == null) return null;

    onProgress?.call(0.15);

    Uint8List bytes;
    try {
      final compressed = await FlutterImageCompress.compressWithFile(
        picked.path,
        minWidth: 1200,
        minHeight: 1200,
        quality: 78,
        format: CompressFormat.jpeg,
      );
      bytes = compressed ?? await picked.readAsBytes();
    } catch (_) {
      bytes = await picked.readAsBytes();
    }

    onProgress?.call(0.45);

    final request = http.MultipartRequest('POST', CloudinaryConfig.uploadUri)
      ..fields['upload_preset'] = CloudinaryConfig.uploadPreset
      ..fields['folder'] = folder
      ..files.add(
        http.MultipartFile.fromBytes(
          'file',
          bytes,
          filename: 'glowup_${DateTime.now().millisecondsSinceEpoch}.jpg',
        ),
      );

    try {
      final streamed = await request.send();
      onProgress?.call(0.85);
      final response = await http.Response.fromStream(streamed);
      if (response.statusCode < 200 || response.statusCode >= 300) {
        debugPrint(
          'Cloudinary upload failed (${response.statusCode}): ${response.body}',
        );
        throw MediaUploadException(
          'Image upload failed (${response.statusCode}). Please try again.',
        );
      }
      final body = jsonDecode(response.body) as Map<String, dynamic>;
      final secureUrl = body['secure_url'] as String?;
      if (secureUrl == null || secureUrl.isEmpty) {
        debugPrint('Cloudinary missing secure_url: ${response.body}');
        throw const MediaUploadException('Cloudinary did not return a URL.');
      }
      debugPrint('Cloudinary upload succeeded: $secureUrl');
      onProgress?.call(1.0);
      return secureUrl;
    } on MediaUploadException {
      rethrow;
    } catch (e, st) {
      debugPrint('Cloudinary upload network error: $e\n$st');
      throw const MediaUploadException(
        'Network error while uploading image. Check your connection.',
      );
    }
  }
}
