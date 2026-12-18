import 'package:image_picker/image_picker.dart';

import '../../features/owner/catalog/domain/entities/product.dart';

class ImageUploadValidationException implements Exception {
  const ImageUploadValidationException(this.message);
  final String message;

  @override
  String toString() => message;
}

class ImageUploadHelper {
  const ImageUploadHelper._();

  static const int maxFileSizeBytes = 2 * 1024 * 1024; // 2 MB
  static const Set<String> allowedExtensions = {'jpg', 'jpeg', 'png', 'webp'};

  static Future<SelectedUploadImage?> pickValidatedImage({
    ImageSource source = ImageSource.gallery,
    ImagePicker? picker,
  }) async {
    final activePicker = picker ?? ImagePicker();
    final file = await activePicker.pickImage(
      source: source,
      maxWidth: 1280,
      maxHeight: 1280,
      imageQuality: 85,
    );
    if (file == null) return null;

    final fileName = file.name.trim();
    final ext = _extractExtension(fileName);
    if (!allowedExtensions.contains(ext)) {
      throw const ImageUploadValidationException(
        'Format gambar harus JPG, PNG, atau WEBP.',
      );
    }

    final bytes = await file.readAsBytes();
    if (bytes.isEmpty) {
      throw const ImageUploadValidationException(
        'File gambar kosong atau tidak dapat dibaca.',
      );
    }
    if (bytes.lengthInBytes > maxFileSizeBytes) {
      throw const ImageUploadValidationException(
        'Ukuran gambar maksimal 2 MB.',
      );
    }

    final mimeType = switch (ext) {
      'png' => 'image/png',
      'webp' => 'image/webp',
      _ => 'image/jpeg',
    };

    return SelectedUploadImage(
      fileName: fileName,
      bytes: bytes,
      mimeType: mimeType,
    );
  }

  static String _extractExtension(String fileName) {
    final dotIndex = fileName.lastIndexOf('.');
    if (dotIndex == -1 || dotIndex == fileName.length - 1) return '';
    return fileName.substring(dotIndex + 1).toLowerCase();
  }
}
