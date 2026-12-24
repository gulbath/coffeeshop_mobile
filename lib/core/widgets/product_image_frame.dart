import 'dart:convert';
import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';

import '../../app/theme/app_colors.dart';
import '../../app/theme/app_tokens.dart';
import 'roast_ledger_logo.dart';

/// Bingkai foto produk/menu yang proporsional, rapi, dan konsisten di seluruh
/// layar (Katalog Owner, Form Produk, dan POS Kasir).
///
/// Mendukung `localImageBytes`, data URI base64, maupun URL gambar jaringan
/// dengan framing `BoxFit.cover` beresolusi halus (`FilterQuality.high`).
class ProductImageFrame extends StatelessWidget {
  const ProductImageFrame({
    super.key,
    this.localImageBytes,
    this.imageUrl,
    this.borderRadius = AppRadius.input,
    this.placeholderIconSize = 32,
    this.aspectRatio,
    this.showBorder = true,
  });

  final Uint8List? localImageBytes;
  final String? imageUrl;
  final double borderRadius;
  final double placeholderIconSize;
  final double? aspectRatio;
  final bool showBorder;

  Uint8List? _resolveMemoryBytes() {
    if (localImageBytes != null && localImageBytes!.isNotEmpty) {
      return localImageBytes;
    }
    final url = imageUrl;
    if (url != null && url.startsWith('data:')) {
      final commaIdx = url.indexOf(',');
      if (commaIdx != -1 && commaIdx + 1 < url.length) {
        try {
          return base64Decode(url.substring(commaIdx + 1));
        } catch (_) {
          return null;
        }
      }
    }
    return null;
  }

  Widget _buildPlaceholder() {
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color(0xFFF6F1EC),
            AppColors.secondarySurface,
          ],
        ),
      ),
      child: Center(
        child: CoffeeCupGlyph(size: placeholderIconSize),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final memoryBytes = _resolveMemoryBytes();
    final hasNetworkUrl = memoryBytes == null &&
        imageUrl != null &&
        imageUrl!.trim().isNotEmpty &&
        !imageUrl!.startsWith('data:');

    Widget content;
    if (memoryBytes != null) {
      content = Image.memory(
        memoryBytes,
        fit: BoxFit.cover,
        alignment: Alignment.center,
        width: double.infinity,
        height: double.infinity,
        filterQuality: FilterQuality.high,
        gaplessPlayback: true,
        errorBuilder: (_, _, _) => _buildPlaceholder(),
      );
    } else if (hasNetworkUrl) {
      content = Image.network(
        imageUrl!.trim(),
        fit: BoxFit.cover,
        alignment: Alignment.center,
        width: double.infinity,
        height: double.infinity,
        filterQuality: FilterQuality.high,
        loadingBuilder: (context, child, progress) {
          if (progress == null) return child;
          return _buildPlaceholder();
        },
        errorBuilder: (_, _, _) => _buildPlaceholder(),
      );
    } else {
      content = _buildPlaceholder();
    }

    final frame = Container(
      decoration: BoxDecoration(
        color: AppColors.secondarySurface,
        borderRadius: BorderRadius.circular(borderRadius),
        border: showBorder
            ? Border.all(
                color: AppColors.border.withValues(alpha: 0.85),
                width: 1,
              )
            : null,
      ),
      clipBehavior: Clip.antiAlias,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(
          showBorder ? (borderRadius - 1).clamp(0, borderRadius) : borderRadius,
        ),
        child: content,
      ),
    );

    if (aspectRatio != null) {
      return AspectRatio(
        aspectRatio: aspectRatio!,
        child: frame,
      );
    }
    return frame;
  }
}
