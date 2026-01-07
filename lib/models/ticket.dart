class TicketInfo {
  final int? id;
  final String qrCode;
  final String status; // "available" | "used" | "expired"

  TicketInfo({required this.qrCode, required this.status, this.id});

  factory TicketInfo.fromJson(Map<String, dynamic> json) {
    return TicketInfo(
      id: json['id'] is int ? json['id'] as int : int.tryParse('${json['id']}'),
      qrCode: (json['qr_code'] ?? '').toString(),
      status: (json['status'] ?? 'available').toString(),
    );
  }
}
