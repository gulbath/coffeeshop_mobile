import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:uuid/uuid.dart';

/// Penyimpanan berkas media lokal (foto produk & bukti struk pengeluaran)
/// pada direktori dokumen aplikasi agar bertahan saat offline & restart.
class LocalFileStorage {
  LocalFileStorage({this._overrideDirectory});

  final Directory? _overrideDirectory;
  static const Uuid _uuid = Uuid();

  Future<String?> saveBytes({
    required String folder,
    required String fileName,
    required Uint8List bytes,
  }) async {
    if (kIsWeb || bytes.isEmpty) return null;
    try {
      final baseDir =
          _overrideDirectory ?? await getApplicationDocumentsDirectory();
      final targetDir = Directory(p.join(baseDir.path, 'lima_media', folder));
      if (!await targetDir.exists()) {
        await targetDir.create(recursive: true);
      }

      final sanitized = fileName.replaceAll(RegExp(r'[^a-zA-Z0-9._-]'), '_');
      final uniqueName = '${_uuid.v4()}_$sanitized';
      final file = File(p.join(targetDir.path, uniqueName));
      await file.writeAsBytes(bytes, flush: true);
      return file.path;
    } catch (_) {
      return null;
    }
  }

  Future<Uint8List?> readBytes(String? filePath) async {
    if (kIsWeb || filePath == null || filePath.isEmpty) return null;
    try {
      final file = File(filePath);
      if (!await file.exists()) return null;
      return await file.readAsBytes();
    } catch (_) {
      return null;
    }
  }
}

final localFileStorageProvider = Provider<LocalFileStorage>((ref) {
  return LocalFileStorage();
});
