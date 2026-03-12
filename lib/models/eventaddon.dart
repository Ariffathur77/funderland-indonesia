import 'package:equatable/equatable.dart';

class EventAddOn extends Equatable {
  final int id;
  final String name;
  final int price;
  final int? promoPrice;
  final DateTime? promoStartDate;
  final DateTime? promoEndDate;
  final bool isActive;

  const EventAddOn({
    required this.id,
    required this.name,
    required this.price,
    this.promoPrice,
    this.promoStartDate,
    this.promoEndDate,
    required this.isActive,
  });

  static int _toInt(dynamic v) {
    if (v == null) return 0;
    if (v is int) return v;
    if (v is num) return v.toInt();

    final s = v.toString().trim();
    if (s.isEmpty) return 0;

    // ✅ "9.999" / "Rp 9.999" / "9,999" => "9999"
    final digits = s.replaceAll(RegExp(r'[^0-9]'), '');
    return int.tryParse(digits) ?? 0;
  }

  static DateTime? _toDt(dynamic v) {
    if (v == null) return null;
    final s = v.toString().trim();
    if (s.isEmpty) return null;
    return DateTime.tryParse(s);
  }

  factory EventAddOn.fromJson(Map<String, dynamic> json) {
    // Safe bool parsing with default value
    bool safeIsActive = false;
    final ia = json['is_active'];
    if (ia is bool) {
      safeIsActive = ia;
    } else if (ia != null) {
      final s = ia.toString().trim().toLowerCase();
      safeIsActive = (s == 'true' || s == '1' || s == 'yes' || s == 'on');
    }

    return EventAddOn(
      id: _toInt(json['id']),
      name: (json['name'] ?? '').toString(),
      price: _toInt(json['price']),
      promoPrice: json['promo_price'] == null
          ? null
          : _toInt(json['promo_price']),
      promoStartDate: _toDt(json['promo_start_date']),
      promoEndDate: _toDt(json['promo_end_date']),
      isActive: safeIsActive,
    );
  }

  @override
  List<Object?> get props => [
    id,
    name,
    price,
    promoPrice,
    promoStartDate,
    promoEndDate,
    isActive,
  ];

  /// Check if a date is within range (inclusive)
  bool _inRange(DateTime now, DateTime start, DateTime end) {
    return !now.isBefore(start) && !now.isAfter(end);
  }

  /// Calculate effective price (price - promo discount if in promo period)
  int get effectivePrice {
    // normal
    if (promoPrice == null || promoPrice! <= 0) return price;
    if (promoStartDate == null || promoEndDate == null) return price;

    final now = DateTime.now();
    if (_inRange(now, promoStartDate!, promoEndDate!)) {
      return promoPrice!; // ✅ pakai harga promo langsung
    }
    return price;
  }

  /// Check if currently in promo period (inclusive)
  bool get isInPromoPeriod {
    if (promoPrice == null || promoStartDate == null || promoEndDate == null) {
      return false;
    }
    final now = DateTime.now();
    return _inRange(now, promoStartDate!, promoEndDate!);
  }
}
