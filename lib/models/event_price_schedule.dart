// lib/models/event_price_schedule.dart
import 'package:intl/intl.dart';

class EventPriceSchedule {
  final int id;
  final String name;
  final DateTime startDate;
  final DateTime endDate;
  final int? ticketPrice;
  final int? weekendPrice;
  final int? companionTicketPrice;
  final int? companionWeekendPrice;
  final bool isActive;

  const EventPriceSchedule({
    required this.id,
    required this.name,
    required this.startDate,
    required this.endDate,
    this.ticketPrice,
    this.weekendPrice,
    this.companionTicketPrice,
    this.companionWeekendPrice,
    required this.isActive,
  });

  factory EventPriceSchedule.fromJson(Map<String, dynamic> j) =>
      EventPriceSchedule(
        id: j['id'] as int,
        name: j['name'] as String,
        startDate: DateTime.parse(j['start_date'] as String),
        endDate: DateTime.parse(j['end_date'] as String),
        ticketPrice: j['ticket_price'] as int?,
        weekendPrice: j['weekend_price'] as int?,
        companionTicketPrice: j['companion_ticket_price'] as int?,
        companionWeekendPrice: j['companion_weekend_price'] as int?,
        isActive: j['is_active'] as bool? ?? true,
      );

  Map<String, dynamic> toJson() => {
    'name': name,
    'start_date': DateFormat('yyyy-MM-dd').format(startDate),
    'end_date': DateFormat('yyyy-MM-dd').format(endDate),
    if (ticketPrice != null) 'ticket_price': ticketPrice,
    if (weekendPrice != null) 'weekend_price': weekendPrice,
    if (companionTicketPrice != null)
      'companion_ticket_price': companionTicketPrice,
    if (companionWeekendPrice != null)
      'companion_weekend_price': companionWeekendPrice,
    'is_active': isActive,
  };

  EventPriceSchedule copyWith({bool? isActive}) => EventPriceSchedule(
    id: id,
    name: name,
    startDate: startDate,
    endDate: endDate,
    ticketPrice: ticketPrice,
    weekendPrice: weekendPrice,
    companionTicketPrice: companionTicketPrice,
    companionWeekendPrice: companionWeekendPrice,
    isActive: isActive ?? this.isActive,
  );

  /// Apakah schedule ini berlaku untuk tanggal tertentu
  bool isActiveOn(DateTime date) {
    if (!isActive) return false;
    final d = DateTime(date.year, date.month, date.day);
    final s = DateTime(startDate.year, startDate.month, startDate.day);
    final e = DateTime(endDate.year, endDate.month, endDate.day);
    return !d.isBefore(s) && !d.isAfter(e);
  }
}
