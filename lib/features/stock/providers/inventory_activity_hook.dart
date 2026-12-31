import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Payload event audit yang dikirim melalui hook opsional [onActivityLoggedProvider]
/// agar Anggota 4 dapat menyambungkannya ke `ActivityLogService` tanpa mengubah modul Anggota 2.
@immutable
class InventoryActivityEvent {
  const InventoryActivityEvent({
    required this.action,
    required this.module,
    required this.entityId,
    required this.description,
    required this.timestamp,
    this.metadata = const <String, dynamic>{},
  });

  /// Kode aksi singkat (misal: `ingredient.created`, `stock.in`, `stock.pos_deduct`, `product.updated`).
  final String action;

  /// Nama modul asal (`stock`, `products`, `categories`, `recipes`, `notifications`).
  final String module;

  /// ID entitas terkait.
  final String entityId;

  /// Ringkasan aksi yang mudah dibaca manusia untuk ditampilkan di Activity Log.
  final String description;

  /// Waktu kejadian.
  final DateTime timestamp;

  /// Data tambahan opsional (misal perubahan harga, jumlah stok, atau referensi order POS).
  final Map<String, dynamic> metadata;

  Map<String, dynamic> toMap() {
    return <String, dynamic>{
      'action': action,
      'module': module,
      'entityId': entityId,
      'description': description,
      'timestamp': timestamp.toIso8601String(),
      'metadata': metadata,
    };
  }

  @override
  String toString() {
    return 'InventoryActivityEvent(action: $action, module: $module, '
        'entityId: $entityId, description: $description, timestamp: $timestamp)';
  }
}

/// Signature callback audit opsional untuk integrasi Anggota 4 (Activity Log).
typedef OnActivityLogged = void Function(InventoryActivityEvent event);

/// Notifier penyimpan callback opsional `onActivityLogged`.
///
/// Anggota 4 dapat menyambungkan `ActivityLogService` melalui:
/// - `ProviderScope(overrides: [onActivityLoggedProvider.overrideWith(...)])`, atau
/// - `ref.read(onActivityLoggedProvider.notifier).setOnActivityLogged(callback)`.
class ActivityLogHookNotifier extends Notifier<OnActivityLogged?> {
  @override
  OnActivityLogged? build() => null;

  void setOnActivityLogged(OnActivityLogged? onActivityLogged) {
    state = onActivityLogged;
  }
}

/// Kontrak Integrasi Tim (Anggota 4 - Audit): callback/hook opsional `onActivityLogged`.
final onActivityLoggedProvider =
    NotifierProvider<ActivityLogHookNotifier, OnActivityLogged?>(
  ActivityLogHookNotifier.new,
);

/// Helper internal untuk memancarkan event audit secara aman (no-op jika belum disambungkan).
void emitInventoryActivity(
  Ref ref, {
  required String action,
  required String module,
  required String entityId,
  required String description,
  Map<String, dynamic> metadata = const <String, dynamic>{},
}) {
  final callback = ref.read(onActivityLoggedProvider);
  if (callback == null) return;
  callback(
    InventoryActivityEvent(
      action: action,
      module: module,
      entityId: entityId,
      description: description,
      timestamp: DateTime.now(),
      metadata: metadata,
    ),
  );
}
