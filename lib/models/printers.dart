import 'package:json_annotation/json_annotation.dart';
import 'json_converters.dart';

part 'printers.g.dart';

@JsonSerializable(explicitToJson: true)
class Printers {
  final bool ok;

  @JsonKey(defaultValue: <BackendPrinter>[])
  final List<BackendPrinter> printers;

  const Printers({required this.ok, required this.printers});

  factory Printers.fromJson(Map<String, dynamic> json) =>
      _$PrintersFromJson(json);

  Map<String, dynamic> toJson() => _$PrintersToJson(this);
}

@JsonSerializable(explicitToJson: true)
class BackendPrinter {
  @IntFromAnyConverter()
  final int id;

  @JsonKey(name: 'agent_id', defaultValue: '')
  final String agentId;

  @JsonKey(name: 'printer_key', defaultValue: '')
  final String printerKey;

  @JsonKey(name: 'display_name', defaultValue: '')
  final String displayName;

  final PrinterMeta meta;

  const BackendPrinter({
    required this.id,
    required this.agentId,
    required this.printerKey,
    required this.displayName,
    required this.meta,
  });

  factory BackendPrinter.fromJson(Map<String, dynamic> json) {
    return BackendPrinter(
      id: const IntFromAnyConverter().fromJson(json['id']),
      agentId: (json['agent_id'] ?? '').toString(),
      printerKey: (json['printer_key'] ?? '').toString(),
      displayName: (json['display_name'] ?? '').toString(),
      meta: json['meta'] is Map
          ? PrinterMeta.fromJson(Map<String, dynamic>.from(json['meta']))
          : PrinterMeta.empty,
    );
  }

  Map<String, dynamic> toJson() => _$BackendPrinterToJson(this);

  // helpers
  String get port => meta.port;
  String get driver => meta.driver;
  bool get isDefault => meta.isDefault;
  int get statusCode => meta.statusCode;
  bool get workOffline => meta.workOffline;

  String get statusText => workOffline ? 'Offline' : 'Online';
}

@JsonSerializable()
class PrinterMeta {
  final String port;
  final String driver;

  @JsonKey(name: 'is_default')
  @BoolFromAnyConverter()
  final bool isDefault;

  @JsonKey(name: 'status_code')
  @IntFromAnyConverter()
  final int statusCode;

  @JsonKey(name: 'work_offline')
  @BoolFromAnyConverter()
  final bool workOffline;

  const PrinterMeta({
    required this.port,
    required this.driver,
    required this.isDefault,
    required this.statusCode,
    required this.workOffline,
  });

  static const empty = PrinterMeta(
    port: '',
    driver: '',
    isDefault: false,
    statusCode: 0,
    workOffline: false,
  );

  factory PrinterMeta.fromJson(Map<String, dynamic> json) =>
      _$PrinterMetaFromJson(json);

  Map<String, dynamic> toJson() => _$PrinterMetaToJson(this);
}
