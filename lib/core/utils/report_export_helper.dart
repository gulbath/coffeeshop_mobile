import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

class ReportExportHelper {
  const ReportExportHelper._();

  static Future<String> saveAndShareBytes({
    required Uint8List bytes,
    required String fileName,
    required String mimeType,
    String? shareText,
  }) async {
    if (kIsWeb) {
      final xFile = XFile.fromData(
        bytes,
        name: fileName,
        mimeType: mimeType,
      );
      await SharePlus.instance.share(
        ShareParams(
          files: [xFile],
          text: shareText ?? fileName,
        ),
      );
      return fileName;
    }

    final dir = await getTemporaryDirectory();
    final file = File('${dir.path}/$fileName');
    await file.writeAsBytes(bytes, flush: true);

    await SharePlus.instance.share(
      ShareParams(
        files: [XFile(file.path, mimeType: mimeType, name: fileName)],
        text: shareText ?? fileName,
      ),
    );
    return file.path;
  }
}
