import 'dart:typed_data';
import 'package:equatable/equatable.dart';
import 'package:funderland_indonesia/models/device.dart';
import 'package:funderland_indonesia/models/event_category.dart';
import 'package:funderland_indonesia/models/event_location.dart';
import 'package:funderland_indonesia/models/event_price_schedule.dart';
import 'package:funderland_indonesia/models/sale_event.dart';
import 'package:json_annotation/json_annotation.dart';

part 'event_management.g.dart';

@JsonSerializable(explicitToJson: true)
class EventManagement extends Equatable {
  final int id;
  final String name;
  final String? description;

  @JsonKey(name: 'ticket_price')
  final int? ticketPrice;

  @JsonKey(name: 'weekend_price')
  final int? weekendPrice;

  @JsonKey(name: 'companion_ticket_price')
  final int? companionTicketPrice;

  @JsonKey(name: 'companion_weekend_price')
  final int? companionWeekendPrice;

  @JsonKey(name: 'free_companion')
  final bool freeCompanion;

  // ✅ NEW: allowed payment methods
  // backend: cash_enabled, midtrans_enabled
  @JsonKey(name: 'cash_enabled')
  final bool cashEnabled;

  @JsonKey(name: 'midtrans_enabled')
  final bool midtransEnabled;

  @JsonKey(name: 'non_tunai_enabled')
  final bool nonTunaiEnabled;

  @JsonKey(name: 'promo_b2g1_enabled')
  final bool promoB2g1Enabled;

  @JsonKey(name: 'promo_b2g1_min_qty')
  final int promoB2g1MinQty;

  @JsonKey(name: 'promo_b2g1_get_qty')
  final int promoB2g1GetQty;

  final double? percent;

  @JsonKey(name: 'promo_enabled')
  final bool promoEnabled;

  @JsonKey(name: 'promo_price')
  final int? promoPrice;

  @JsonKey(name: 'promo_weekend_price')
  final int? promoWeekendPrice;

  // ✅ NEW: promo period
  @JsonKey(name: 'promo_start_date')
  final DateTime? promoStartDate;

  @JsonKey(name: 'promo_end_date')
  final DateTime? promoEndDate;

  @JsonKey(name: 'start_date')
  final DateTime startDate;

  @JsonKey(name: 'end_date')
  final DateTime endDate;

  @JsonKey(name: 'banner_image')
  final String? bannerImage;

  @JsonKey(name: 'created_at')
  final DateTime createdAt;

  @JsonKey(name: 'updated_at')
  final DateTime updatedAt;

  final EventCategory category;
  final EventLocation location;
  final List<Device> devices;

  /// ✅ Sale events untuk CASH transaction (pakai sale_event_id yang valid)
  @JsonKey(name: 'sale_events')
  final List<SaleEvent> saleEvents;

  /// ✅ Price schedules untuk harga khusus periode tertentu
  @JsonKey(name: 'price_schedules')
  final List<EventPriceSchedule> priceSchedules;

  // ✅ WEB UPLOAD SUPPORT (tidak ikut json)
  @JsonKey(ignore: true)
  final Uint8List? bannerBytes;

  @JsonKey(ignore: true)
  final String? bannerFileName;

  const EventManagement({
    required this.id,
    required this.name,
    this.description,
    required this.ticketPrice,
    this.weekendPrice,
    required this.companionTicketPrice,
    this.companionWeekendPrice,
    required this.freeCompanion,

    // ✅ NEW (default aman)
    this.cashEnabled = true,
    this.midtransEnabled = true,
    this.nonTunaiEnabled = true,

    this.promoB2g1Enabled = false,
    this.promoB2g1MinQty = 2,
    this.promoB2g1GetQty = 1,

    this.percent,

    required this.promoEnabled,
    this.promoPrice,
    this.promoWeekendPrice,
    this.promoStartDate,
    this.promoEndDate,
    required this.startDate,
    required this.endDate,
    this.bannerImage,
    required this.createdAt,
    required this.updatedAt,
    required this.category,
    required this.location,
    required this.devices,
    this.saleEvents = const [],
    this.priceSchedules = const [],
    this.bannerBytes,
    this.bannerFileName,
  });

  factory EventManagement.fromJson(Map<String, dynamic> json) {
    // Parse saleEvents manually - support both snake_case and camelCase
    List<SaleEvent> saleEventsList = const [];
    final saleEventsData = json['sale_events'] ?? json['saleEvents'];
    if (saleEventsData != null && saleEventsData is List) {
      try {
        saleEventsList = (saleEventsData)
            .map((item) => SaleEvent.fromJson(item as Map<String, dynamic>))
            .toList();
      } catch (_) {
        saleEventsList = const [];
      }
    }

    // ✅ payment methods (support snake_case + camelCase)
    final cashEnabled =
        _parseBool(json['cash_enabled'] ?? json['cashEnabled']) ?? true;
    final midtransEnabled =
        _parseBool(json['midtrans_enabled'] ?? json['midtransEnabled']) ?? true;
    final nonTunaiEnabled =
        _parseBool(json['non_tunai_enabled'] ?? json['nonTunaiEnabled']) ??
        true;

    // ✅ safety: minimal 1 harus true
    final anyTrue = cashEnabled || midtransEnabled || nonTunaiEnabled;
    final fixedCash = !anyTrue ? true : cashEnabled;
    final fixedMidtrans = !anyTrue ? true : midtransEnabled;
    final fixedNonTunai = !anyTrue ? true : nonTunaiEnabled;

    return EventManagement(
      id: json['id'] is int
          ? json['id'] as int
          : int.tryParse('${json['id']}') ?? 0,
      name: json['name']?.toString() ?? '',
      description: json['description']?.toString(),

      ticketPrice:
          _parsePrice(json['ticket_price']) ??
          _parsePrice(json['ticketPrice']) ??
          _parsePrice(json['price']),

      weekendPrice:
          _parsePrice(json['weekend_price']) ??
          _parsePrice(json['weekendPrice']) ??
          _parsePrice(json['price_weekend']),

      companionTicketPrice: json['companion_ticket_price'] is int
          ? json['companion_ticket_price'] as int
          : int.tryParse('${json['companion_ticket_price']}'),

      companionWeekendPrice: json['companion_weekend_price'] is int
          ? json['companion_weekend_price'] as int
          : int.tryParse('${json['companion_weekend_price']}'),

      freeCompanion: _parseBool(json['free_companion']) ?? false,

      // ✅ NEW
      cashEnabled: fixedCash,
      midtransEnabled: fixedMidtrans,
      nonTunaiEnabled: fixedNonTunai,

      promoB2g1Enabled:
          _parseBool(json['promo_b2g1_enabled'] ?? json['promoB2g1Enabled']) ??
          false,
      promoB2g1MinQty: json['promo_b2g1_min_qty'] is int
          ? json['promo_b2g1_min_qty'] as int
          : int.tryParse('${json['promo_b2g1_min_qty'] ?? ''}') ?? 2,
      promoB2g1GetQty: json['promo_b2g1_get_qty'] is int
          ? json['promo_b2g1_get_qty'] as int
          : int.tryParse('${json['promo_b2g1_get_qty'] ?? ''}') ?? 1,

      percent: (json['percent'] as num?)?.toDouble(),

      promoEnabled:
          _parseBool(json['promo_enabled'] ?? json['promoEnabled']) ?? false,

      promoPrice:
          _parsePrice(json['promo_price']) ?? _parsePrice(json['promoPrice']),
      promoWeekendPrice:
          _parsePrice(json['promo_weekend_price']) ??
          _parsePrice(json['promoWeekendPrice']),

      promoStartDate: json['promo_start_date'] != null
          ? DateTime.tryParse(json['promo_start_date'].toString())
          : null,
      promoEndDate: json['promo_end_date'] != null
          ? DateTime.tryParse(json['promo_end_date'].toString())
          : null,

      startDate: json['start_date'] != null
          ? DateTime.tryParse(json['start_date'].toString()) ?? DateTime.now()
          : DateTime.now(),
      endDate: json['end_date'] != null
          ? DateTime.tryParse(json['end_date'].toString()) ?? DateTime.now()
          : DateTime.now(),

      bannerImage: json['banner_image']?.toString(),

      createdAt: json['created_at'] != null
          ? DateTime.tryParse(json['created_at'].toString()) ?? DateTime.now()
          : DateTime.now(),
      updatedAt: json['updated_at'] != null
          ? DateTime.tryParse(json['updated_at'].toString()) ?? DateTime.now()
          : DateTime.now(),

      category: json['category'] != null
          ? EventCategory.fromJson(json['category'] as Map<String, dynamic>)
          : const EventCategory(id: 0, code: '', name: ''),

      location: json['location'] != null
          ? EventLocation.fromJson(json['location'] as Map<String, dynamic>)
          : const EventLocation(id: 0, name: '', address: ''),

      devices: json['devices'] is List
          ? (json['devices'] as List)
                .map((d) => Device.fromJson(d as Map<String, dynamic>))
                .toList()
          : [],

      saleEvents: saleEventsList,

      // ✅ price schedules
      priceSchedules: _parsePriceSchedules(json),
    );
  }

  static List<EventPriceSchedule> _parsePriceSchedules(
    Map<String, dynamic> json,
  ) {
    final data = json['price_schedules'] ?? json['priceSchedules'];
    if (data is! List) return const [];
    return data
        .map(
          (e) =>
              e is Map<String, dynamic> ? EventPriceSchedule.fromJson(e) : null,
        )
        .whereType<EventPriceSchedule>()
        .toList();
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'description': description,
    'ticket_price': ticketPrice,
    'weekend_price': weekendPrice,
    'companion_ticket_price': companionTicketPrice,
    'companion_weekend_price': companionWeekendPrice,
    'free_companion': freeCompanion,

    // ✅ NEW
    'cash_enabled': cashEnabled,
    'midtrans_enabled': midtransEnabled,
    'non_tunai_enabled': nonTunaiEnabled,

    'promo_b2g1_enabled': promoB2g1Enabled,
    'promo_b2g1_min_qty': promoB2g1MinQty,
    'promo_b2g1_get_qty': promoB2g1GetQty,

    'percent': percent,

    'promo_enabled': promoEnabled,
    'promo_price': promoPrice,
    'promo_weekend_price': promoWeekendPrice,
    'promo_start_date': promoStartDate?.toIso8601String(),
    'promo_end_date': promoEndDate?.toIso8601String(),
    'start_date': startDate.toIso8601String(),
    'end_date': endDate.toIso8601String(),
    'banner_image': bannerImage,
    'created_at': createdAt.toIso8601String(),
    'updated_at': updatedAt.toIso8601String(),
    'category': category.toJson(),
    'location': location.toJson(),
    'devices': devices.map((d) => d.toJson()).toList(),
    'sale_events': saleEvents.map((s) => s.toJson()).toList(),
    'price_schedules': priceSchedules.map((s) => s.toJson()).toList(),
  };

  /// ✅ Helper to parse price from various JSON key formats
  static int? _parsePrice(dynamic value) {
    if (value == null) return null;
    if (value is int) return value;
    if (value is double) return value.toInt();
    return int.tryParse('$value');
  }

  /// ✅ Helper parse bool (true/false/1/0/"true")
  static bool? _parseBool(dynamic v) {
    if (v == null) return null;
    if (v is bool) return v;
    if (v is num) return v != 0;
    final s = v.toString().trim().toLowerCase();
    if (s == 'true' || s == '1' || s == 'yes') return true;
    if (s == 'false' || s == '0' || s == 'no') return false;
    return null;
  }

  EventManagement copyWith({
    int? id,
    String? name,
    String? description,
    int? ticketPrice,
    int? weekendPrice,
    int? companionTicketPrice,
    int? companionWeekendPrice,
    bool? freeCompanion,

    // ✅ NEW
    bool? cashEnabled,
    bool? midtransEnabled,
    bool? nonTunaiEnabled,

    bool? promoB2g1Enabled,
    int? promoB2g1MinQty,
    int? promoB2g1GetQty,

    double? percent,

    bool? promoEnabled,
    int? promoPrice,
    int? promoWeekendPrice,
    DateTime? promoStartDate,
    DateTime? promoEndDate,
    DateTime? startDate,
    DateTime? endDate,
    String? bannerImage,
    DateTime? createdAt,
    DateTime? updatedAt,
    EventCategory? category,
    EventLocation? location,
    List<Device>? devices,
    List<SaleEvent>? saleEvents,
    List<EventPriceSchedule>? priceSchedules,
    Uint8List? bannerBytes,
    String? bannerFileName,
    bool clearBannerBytes = false,
  }) {
    // ✅ safety: minimal 1 metode pembayaran true
    final nextCash = cashEnabled ?? this.cashEnabled;
    final nextMid = midtransEnabled ?? this.midtransEnabled;
    final nextNonTunai = nonTunaiEnabled ?? this.nonTunaiEnabled;
    final anyTrue = nextCash || nextMid || nextNonTunai;
    final fixedCash = !anyTrue ? true : nextCash;
    final fixedMid = !anyTrue ? true : nextMid;
    final fixedNonTunai2 = !anyTrue ? true : nextNonTunai;

    return EventManagement(
      id: id ?? this.id,
      name: name ?? this.name,
      description: description ?? this.description,
      ticketPrice: ticketPrice ?? this.ticketPrice,
      weekendPrice: weekendPrice ?? this.weekendPrice,
      companionTicketPrice: companionTicketPrice ?? this.companionTicketPrice,
      companionWeekendPrice:
          companionWeekendPrice ?? this.companionWeekendPrice,
      freeCompanion: freeCompanion ?? this.freeCompanion,

      // ✅ NEW
      cashEnabled: fixedCash,
      midtransEnabled: fixedMid,
      nonTunaiEnabled: fixedNonTunai2,

      promoB2g1Enabled: promoB2g1Enabled ?? this.promoB2g1Enabled,
      promoB2g1MinQty: promoB2g1MinQty ?? this.promoB2g1MinQty,
      promoB2g1GetQty: promoB2g1GetQty ?? this.promoB2g1GetQty,

      percent: percent ?? this.percent,

      promoEnabled: promoEnabled ?? this.promoEnabled,
      promoPrice: promoPrice ?? this.promoPrice,
      promoWeekendPrice: promoWeekendPrice ?? this.promoWeekendPrice,
      promoStartDate: promoStartDate ?? this.promoStartDate,
      promoEndDate: promoEndDate ?? this.promoEndDate,
      startDate: startDate ?? this.startDate,
      endDate: endDate ?? this.endDate,
      bannerImage: bannerImage ?? this.bannerImage,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      category: category ?? this.category,
      location: location ?? this.location,
      devices: devices ?? this.devices,
      saleEvents: saleEvents ?? this.saleEvents,
      priceSchedules: priceSchedules ?? this.priceSchedules,
      bannerBytes: clearBannerBytes ? null : (bannerBytes ?? this.bannerBytes),
      bannerFileName: bannerFileName ?? this.bannerFileName,
    );
  }

  @override
  List<Object?> get props => [
    id,
    name,
    description,
    ticketPrice,
    weekendPrice,
    companionTicketPrice,
    companionWeekendPrice,
    freeCompanion,

    // ✅ NEW
    cashEnabled,
    midtransEnabled,
    nonTunaiEnabled,

    promoB2g1Enabled,
    promoB2g1MinQty,
    promoB2g1GetQty,

    percent,

    promoEnabled,
    promoPrice,
    promoWeekendPrice,
    promoStartDate,
    promoEndDate,
    startDate,
    endDate,
    bannerImage,
    createdAt,
    updatedAt,
    category,
    location,
    devices,
    saleEvents,
    priceSchedules,
    bannerBytes,
    bannerFileName,
  ];
}
