class CashierOption {
  final int id;
  final String name;
  final String username;
  final int? roleId;
  final String? shift; // 'pagi' | 'siang' | 'malam'
  final String? shiftStart; // 'HH:MM'
  final String? shiftEnd; // 'HH:MM'

  const CashierOption({
    required this.id,
    required this.name,
    required this.username,
    this.roleId,
    this.shift,
    this.shiftStart,
    this.shiftEnd,
  });

  factory CashierOption.fromJson(Map<String, dynamic> json) {
    // Helper to safely parse int (handles null/missing field)
    int _safeParseInt(dynamic value) {
      if (value == null) return 0;
      if (value is int) return value;
      if (value is num) return value.toInt();
      return int.tryParse(value.toString()) ?? 0;
    }

    return CashierOption(
      id: _safeParseInt(json['id']),
      name: (json['name'] ?? '').toString(),
      username: (json['username'] ?? '').toString(),
      roleId: json['role_id'] != null ? _safeParseInt(json['role_id']) : null,
      shift: json['shift']?.toString(),
      shiftStart: json['shift_start']?.toString(),
      shiftEnd: json['shift_end']?.toString(),
    );
  }
}
