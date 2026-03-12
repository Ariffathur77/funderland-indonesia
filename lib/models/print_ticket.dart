import 'package:equatable/equatable.dart';

class PrintTicket extends Equatable {
  final int id;
  final String qrCode;
  final String ticketType;
  final String status;

  const PrintTicket({
    required this.id,
    required this.qrCode,
    required this.ticketType,
    required this.status,
  });

  factory PrintTicket.fromJson(Map<String, dynamic> json) {
    return PrintTicket(
      id: (json['id'] ?? 0) as int,
      qrCode: (json['qr_code'] ?? '').toString(),
      ticketType: (json['ticket_type'] ?? 'REGULAR').toString(),
      status: (json['status'] ?? 'valid').toString(),
    );
  }

  @override
  List<Object?> get props => [id, qrCode, ticketType, status];
}
