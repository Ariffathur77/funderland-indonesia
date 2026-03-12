import 'package:json_annotation/json_annotation.dart';
import 'json_converters.dart';

part 'agent_printer.g.dart';

@JsonSerializable()
class AgentPrinter {
  String get printerName => name;

  /// Biar cocok dengan event: printer.id
  @JsonKey(name: 'id')
  @IntFromAnyConverter()
  final int id;

  /// Biar cocok dengan event: printer.name
  @JsonKey(defaultValue: '', readValue: _readPrinterName)
  final String name;

  @JsonKey(defaultValue: '')
  final String description;

  @JsonKey(defaultValue: '')
  final String state;

  /// Kadang server pakai printer_id bukan id
  /// Kita simpan juga kalau kamu butuh
  @JsonKey(name: 'printer_id')
  @IntFromAnyConverter()
  final int printerId;

  /// Opsional
  @JsonKey(name: 'computer_id')
  @IntFromAnyConverter()
  final int computerId;

  @JsonKey(name: 'create_timestamp')
  @IntFromAnyConverter()
  final int createTimestamp;

  const AgentPrinter({
    required this.id,
    required this.name,
    required this.description,
    required this.state,
    required this.printerId,
    required this.computerId,
    required this.createTimestamp,
  });

  static Object? _readPrinterName(Map json, String key) {
    final dn = json['display_name'];
    if (dn is String && dn.trim().isNotEmpty) return dn;

    final n = json['name'];
    if (n is String && n.trim().isNotEmpty) return n;

    final pk = json['printer_key'];
    if (pk is String && pk.trim().isNotEmpty) return pk;

    return '';
  }

  factory AgentPrinter.fromJson(Map<String, dynamic> json) {
    final m = Map<String, dynamic>.from(json);

    // support dua kemungkinan key: id / printer_id
    if (!m.containsKey('id') && m.containsKey('printer_id')) {
      m['id'] = m['printer_id'];
    }
    if (!m.containsKey('printer_id') && m.containsKey('id')) {
      m['printer_id'] = m['id'];
    }

    // ✅ FIX UTAMA: name ambil dari display_name / displayName / printer_key
    final currentName = (m['name'] ?? '').toString().trim();
    if (currentName.isEmpty) {
      final dn = (m['display_name'] ?? m['displayName'] ?? '')
          .toString()
          .trim();
      if (dn.isNotEmpty) {
        m['name'] = dn;
      } else {
        final pk = (m['printer_key'] ?? m['printerKey'] ?? '')
            .toString()
            .trim();
        if (pk.isNotEmpty) m['name'] = pk;
      }
    }

    return _$AgentPrinterFromJson(m);
  }

  Map<String, dynamic> toJson() => _$AgentPrinterToJson(this);
}
