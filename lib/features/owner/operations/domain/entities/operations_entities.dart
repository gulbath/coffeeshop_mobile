class ShopSettings {
  const ShopSettings({
    required this.shopName,
    required this.address,
    required this.phone,
    required this.receiptHeader,
    required this.receiptFooter,
    required this.taxEnabled,
    required this.taxPercent,
    required this.discountEnabled,
    required this.defaultDiscountPercent,
  });

  final String shopName;
  final String address;
  final String phone;
  final String receiptHeader;
  final String receiptFooter;
  final bool taxEnabled;
  final double taxPercent;
  final bool discountEnabled;
  final double defaultDiscountPercent;

  ShopSettings copyWith({
    String? shopName,
    String? address,
    String? phone,
    String? receiptHeader,
    String? receiptFooter,
    bool? taxEnabled,
    double? taxPercent,
    bool? discountEnabled,
    double? defaultDiscountPercent,
  }) {
    return ShopSettings(
      shopName: shopName ?? this.shopName,
      address: address ?? this.address,
      phone: phone ?? this.phone,
      receiptHeader: receiptHeader ?? this.receiptHeader,
      receiptFooter: receiptFooter ?? this.receiptFooter,
      taxEnabled: taxEnabled ?? this.taxEnabled,
      taxPercent: taxPercent ?? this.taxPercent,
      discountEnabled: discountEnabled ?? this.discountEnabled,
      defaultDiscountPercent:
          defaultDiscountPercent ?? this.defaultDiscountPercent,
    );
  }
}

class ActivityLogItem {
  const ActivityLogItem({
    required this.id,
    required this.actorName,
    required this.actorRole,
    required this.action,
    required this.module,
    required this.description,
    required this.createdAt,
  });

  final int id;
  final String actorName;
  final String actorRole;
  final String action;
  final String module;
  final String description;
  final DateTime createdAt;
}

class AppNotificationItem {
  const AppNotificationItem({
    required this.id,
    required this.title,
    required this.body,
    required this.type,
    required this.isRead,
    required this.createdAt,
  });

  final int id;
  final String title;
  final String body;
  final String type;
  final bool isRead;
  final DateTime createdAt;

  AppNotificationItem copyWith({bool? isRead}) {
    return AppNotificationItem(
      id: id,
      title: title,
      body: body,
      type: type,
      isRead: isRead ?? this.isRead,
      createdAt: createdAt,
    );
  }
}
