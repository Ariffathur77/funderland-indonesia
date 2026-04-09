/// Model for Event Add-On (tambahan seperti makanan, souvenir, dll)
class EventAddOn {
  static const _unset = Object();

  final int id;
  final int eventId;
  final String name;
  final int price;
  final int? promoPrice;
  final DateTime? promoStartDate;
  final DateTime? promoEndDate;
  final bool isActive;
  final bool
  printQr; // ✅ Apakah add-on ini akan dicetak QR atau hanya masuk invoice

  EventAddOn({
    required this.id,
    required this.eventId,
    required this.name,
    required this.price,
    this.promoPrice,
    this.promoStartDate,
    this.promoEndDate,
    required this.isActive,
    this.printQr = true, // ✅ Default true untuk backward compatibility
  });

  static int _toInt(dynamic v) => v is int ? v : int.tryParse('$v') ?? 0;

  factory EventAddOn.fromJson(Map<String, dynamic> json) {
    return EventAddOn(
      id: _toInt(json['id']),
      eventId: _toInt(json['event_id'] ?? json['eventId']),
      name: (json['name'] ?? '').toString(),
      price: _toInt(json['price']),
      promoPrice: (json['promo_price'] == null)
          ? null
          : _toInt(json['promo_price']),
      promoStartDate: json['promo_start_date'] != null
          ? DateTime.tryParse(json['promo_start_date'].toString())
          : null,
      promoEndDate: json['promo_end_date'] != null
          ? DateTime.tryParse(json['promo_end_date'].toString())
          : null,
      isActive: (json['is_active'] is bool)
          ? json['is_active'] as bool
          : (json['is_active']?.toString() == 'true' ||
                json['is_active']?.toString() == '1'),
      printQr: json['print_qr'] == null
          ? true // ✅ default true kalau field tidak ada
          : (json['print_qr'] is bool)
          ? json['print_qr'] as bool
          : (json['print_qr']?.toString() == 'true' ||
                json['print_qr']?.toString() == '1'),
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'event_id': eventId,
    'name': name,
    'price': price,
    'promo_price': promoPrice,
    'promo_start_date': promoStartDate?.toIso8601String(),
    'promo_end_date': promoEndDate?.toIso8601String(),
    'is_active': isActive,
    'print_qr': printQr,
  };

  /// Helper untuk menghitung harga efektif berdasarkan promo period
  /// Returns promo price jika dalam periode promo, otherwise regular price
  int get effectivePrice {
    final now = DateTime.now();
    if (promoPrice != null && promoStartDate != null && promoEndDate != null) {
      // Inclusive range check
      final inRange =
          !now.isBefore(promoStartDate!) && !now.isAfter(promoEndDate!);
      if (inRange) {
        // ✅ Promo adalah HARGA JADI (override), bukan potongan
        return promoPrice!;
      }
    }
    return price;
  }

  /// Check apakah sedang dalam promo period (inclusive)
  bool get isInPromoPeriod {
    if (promoPrice == null || promoStartDate == null || promoEndDate == null) {
      return false;
    }
    final now = DateTime.now();
    return !now.isBefore(promoStartDate!) && !now.isAfter(promoEndDate!);
  }

  /// Copy with ability to set null using sentinel pattern
  EventAddOn copyWith({
    int? id,
    int? eventId,
    String? name,
    int? price,
    Object? promoPrice = _unset, // ✅ sentinel to allow null
    DateTime? promoStartDate,
    DateTime? promoEndDate,
    bool? isActive,
    bool? printQr,
  }) {
    return EventAddOn(
      id: id ?? this.id,
      eventId: eventId ?? this.eventId,
      name: name ?? this.name,
      price: price ?? this.price,
      promoPrice: promoPrice == _unset ? this.promoPrice : promoPrice as int?,
      promoStartDate: promoStartDate ?? this.promoStartDate,
      promoEndDate: promoEndDate ?? this.promoEndDate,
      isActive: isActive ?? this.isActive,
      printQr: printQr ?? this.printQr,
    );
  }
}

/// Model untuk pilihan add-on saat transaksi cash
class AddOnSelection {
  final int addOnId;
  final int qty;

  AddOnSelection({required this.addOnId, required this.qty});

  Map<String, dynamic> toJson() => {'add_on_id': addOnId, 'qty': qty};

  AddOnSelection copyWith({int? addOnId, int? qty}) {
    return AddOnSelection(
      addOnId: addOnId ?? this.addOnId,
      qty: qty ?? this.qty,
    );
  }
}

/// Helper universal untuk menghitung harga efektif (bisa dipakai di mana saja)
int effectivePrice({
  required int price,
  int? promoPrice,
  DateTime? promoStart,
  DateTime? promoEnd,
  DateTime? now,
}) {
  // Jika tidak ada promo price, langsung return harga normal
  if (promoPrice == null || promoPrice <= 0) {
    return price;
  }

  // Jika promo start/end tidak ada, return harga normal
  if (promoStart == null || promoEnd == null) {
    return price;
  }

  // Gunakan waktu sekarang jika tidak disupply
  final checkTime = now ?? DateTime.now();

  // Inclusive range check
  final inRange =
      !checkTime.isBefore(promoStart) && !checkTime.isAfter(promoEnd);

  // Jika dalam periode promo (inclusive), return harga promo (override)
  if (inRange) {
    // ✅ Promo adalah HARGA JADI (override), bukan potongan
    return promoPrice;
  }

  // Di luar periode promo, return harga normal
  return price;
}
