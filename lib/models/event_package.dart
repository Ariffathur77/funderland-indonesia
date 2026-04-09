// lib/models/event_package.dart
// Model untuk fitur Paketan (bundling tiket + add-ons dengan diskon)

class EventPackageItem {
  final int addOnId;
  final String addOnName; // untuk display
  final int quantity;

  const EventPackageItem({
    required this.addOnId,
    required this.addOnName,
    required this.quantity,
  });

  factory EventPackageItem.fromJson(Map<String, dynamic> json) {
    return EventPackageItem(
      addOnId: json['add_on_id'] as int,
      addOnName: json['add_on_name'] as String? ?? '',
      quantity: json['quantity'] as int? ?? 1,
    );
  }

  Map<String, dynamic> toJson() => {
    'add_on_id': addOnId,
    'add_on_name': addOnName,
    'quantity': quantity,
  };

  EventPackageItem copyWith({int? addOnId, String? addOnName, int? quantity}) {
    return EventPackageItem(
      addOnId: addOnId ?? this.addOnId,
      addOnName: addOnName ?? this.addOnName,
      quantity: quantity ?? this.quantity,
    );
  }
}

enum PackagePricingMode {
  /// Harga paket = otomatis dihitung dari komponen - diskon %
  automatic,

  /// Harga paket = input manual dari user
  manual,
}

class EventPackage {
  final int id;
  final int eventId;
  final String name;
  final String? description;

  /// Mode harga: otomatis (diskon %) atau manual (harga tetap)
  final PackagePricingMode pricingMode;

  /// Persen diskon (0-100), dipakai kalau pricingMode = automatic
  final double? discountPercent;

  /// Harga manual paket, dipakai kalau pricingMode = manual
  final int? fixedPrice;

  final bool isActive;
  final List<EventPackageItem> items;

  const EventPackage({
    required this.id,
    required this.eventId,
    required this.name,
    this.description,
    required this.pricingMode,
    this.discountPercent,
    this.fixedPrice,
    required this.isActive,
    required this.items,
  });

  /// Hitung harga normal semua komponen (tiket sudah di-handle di level transaksi,
  /// di sini hanya total add-ons dalam paket).
  /// [addOnPrices] = map addOnId -> harga efektif saat ini
  int computeAddOnsTotal(Map<int, int> addOnPrices) {
    int total = 0;
    for (final item in items) {
      final price = addOnPrices[item.addOnId] ?? 0;
      total += price * item.quantity;
    }
    return total;
  }

  /// Harga final add-ons dalam paket setelah diskon/manual
  int computeFinalAddOnsPrice(Map<int, int> addOnPrices) {
    if (pricingMode == PackagePricingMode.manual && fixedPrice != null) {
      return fixedPrice!;
    }
    final total = computeAddOnsTotal(addOnPrices);
    if (discountPercent != null && discountPercent! > 0) {
      return (total * (1 - discountPercent! / 100)).round();
    }
    return total;
  }

  /// Berapa rupiah yang dihemat
  int computeSavings(Map<int, int> addOnPrices) {
    final normal = computeAddOnsTotal(addOnPrices);
    final final_ = computeFinalAddOnsPrice(addOnPrices);
    return (normal - final_).clamp(0, normal);
  }

  factory EventPackage.fromJson(Map<String, dynamic> json) {
    return EventPackage(
      id: json['id'] as int,
      eventId: json['event_id'] as int,
      name: json['name'] as String,
      description: json['description'] as String?,
      pricingMode: (json['pricing_mode'] as String?) == 'manual'
          ? PackagePricingMode.manual
          : PackagePricingMode.automatic,
      discountPercent: (json['discount_percent'] as num?)?.toDouble(),
      fixedPrice: json['fixed_price'] as int?,
      isActive: json['is_active'] as bool? ?? true,
      items: (json['items'] as List<dynamic>? ?? [])
          .map((e) => EventPackageItem.fromJson(e as Map<String, dynamic>))
          .toList(),
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'event_id': eventId,
    'name': name,
    'description': description,
    'pricing_mode': pricingMode == PackagePricingMode.manual
        ? 'manual'
        : 'automatic',
    'discount_percent': discountPercent,
    'fixed_price': fixedPrice,
    'is_active': isActive,
    'items': items.map((e) => e.toJson()).toList(),
  };

  EventPackage copyWith({
    int? id,
    int? eventId,
    String? name,
    String? description,
    PackagePricingMode? pricingMode,
    double? discountPercent,
    int? fixedPrice,
    bool? isActive,
    List<EventPackageItem>? items,
  }) {
    return EventPackage(
      id: id ?? this.id,
      eventId: eventId ?? this.eventId,
      name: name ?? this.name,
      description: description ?? this.description,
      pricingMode: pricingMode ?? this.pricingMode,
      discountPercent: discountPercent ?? this.discountPercent,
      fixedPrice: fixedPrice ?? this.fixedPrice,
      isActive: isActive ?? this.isActive,
      items: items ?? this.items,
    );
  }
}
