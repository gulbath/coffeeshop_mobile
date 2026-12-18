import '../../../../../core/utils/json_parsers.dart';
import '../../domain/entities/operations_entities.dart';

class ShopSettingsModel extends ShopSettings {
  const ShopSettingsModel({
    required super.shopName,
    required super.address,
    required super.phone,
    required super.receiptHeader,
    required super.receiptFooter,
    required super.taxEnabled,
    required super.taxPercent,
    required super.discountEnabled,
    required super.defaultDiscountPercent,
  });

  factory ShopSettingsModel.fromJson(Map<String, dynamic> json) {
    return ShopSettingsModel(
      shopName: (json['shop_name'] ?? json['store_name'] ?? 'LIMA')
          .toString()
          .trim(),
      address: (json['address'] ?? json['shop_address'] ?? '').toString().trim(),
      phone: (json['phone'] ?? json['contact'] ?? '').toString().trim(),
      receiptHeader: (json['receipt_header'] ?? '').toString().trim(),
      receiptFooter:
          (json['receipt_footer'] ?? 'Terima kasih telah berkunjung!')
              .toString()
              .trim(),
      taxEnabled: JsonParsers.parseBool(json['tax_enabled'], fallback: false),
      taxPercent: JsonParsers.parseDouble(json['tax_percent'] ?? json['tax_rate']),
      discountEnabled:
          JsonParsers.parseBool(json['discount_enabled'], fallback: false),
      defaultDiscountPercent: JsonParsers.parseDouble(
        json['default_discount_percent'] ?? json['discount_rate'],
      ),
    );
  }

  Map<String, dynamic> toJson() => {
        'shop_name': shopName,
        'address': address,
        'phone': phone,
        'receipt_header': receiptHeader,
        'receipt_footer': receiptFooter,
        'tax_enabled': taxEnabled,
        'tax_percent': taxPercent,
        'discount_enabled': discountEnabled,
        'default_discount_percent': defaultDiscountPercent,
      };
}

class ActivityLogItemModel extends ActivityLogItem {
  const ActivityLogItemModel({
    required super.id,
    required super.actorName,
    required super.actorRole,
    required super.action,
    required super.module,
    required super.description,
    required super.createdAt,
  });

  factory ActivityLogItemModel.fromJson(Map<String, dynamic> json) {
    final user = json['user'] is Map<String, dynamic>
        ? json['user'] as Map<String, dynamic>
        : null;

    return ActivityLogItemModel(
      id: JsonParsers.parseInt(json['id']),
      actorName: (json['actor_name'] ?? user?['name'] ?? 'Sistem')
          .toString()
          .trim(),
      actorRole: (json['actor_role'] ?? user?['role'] ?? 'owner')
          .toString()
          .trim(),
      action: (json['action'] ?? 'update').toString().trim(),
      module: (json['module'] ?? 'system').toString().trim(),
      description: (json['description'] ?? '').toString().trim(),
      createdAt:
          JsonParsers.parseDateTime(json['created_at']) ?? DateTime.now(),
    );
  }
}

class AppNotificationItemModel extends AppNotificationItem {
  const AppNotificationItemModel({
    required super.id,
    required super.title,
    required super.body,
    required super.type,
    required super.isRead,
    required super.createdAt,
  });

  factory AppNotificationItemModel.fromJson(Map<String, dynamic> json) {
    return AppNotificationItemModel(
      id: JsonParsers.parseInt(json['id']),
      title: (json['title'] ?? 'Notifikasi').toString().trim(),
      body: (json['body'] ?? json['message'] ?? '').toString().trim(),
      type: (json['type'] ?? 'low_stock').toString().trim(),
      isRead: JsonParsers.parseBool(
        json['is_read'],
        fallback: json['read_at'] != null,
      ),
      createdAt:
          JsonParsers.parseDateTime(json['created_at']) ?? DateTime.now(),
    );
  }
}
