import 'package:json_annotation/json_annotation.dart';
import 'json_converters.dart';

part 'printers_by_agent.g.dart';

@JsonSerializable(explicitToJson: true)
class PrintersByAgentResponse {
  final bool ok;

  @JsonKey(name: 'total_agents')
  final int totalAgents;

  @JsonKey(name: 'total_printers')
  final int totalPrinters;

  @JsonKey(defaultValue: <AgentWithPrinters>[])
  final List<AgentWithPrinters> agents;

  const PrintersByAgentResponse({
    required this.ok,
    required this.totalAgents,
    required this.totalPrinters,
    required this.agents,
  });

  factory PrintersByAgentResponse.fromJson(Map<String, dynamic> json) =>
      _$PrintersByAgentResponseFromJson(json);

  Map<String, dynamic> toJson() => _$PrintersByAgentResponseToJson(this);
}

@JsonSerializable(explicitToJson: true)
class AgentWithPrinters {
  @JsonKey(name: 'agent_id', defaultValue: '')
  final String agentId;

  @JsonKey(defaultValue: '')
  final String name;

  @JsonKey(defaultValue: '')
  final String location;

  @JsonKey(defaultValue: '')
  final String ip;

  @JsonKey(name: 'last_seen')
  @IntFromAnyConverter()
  final int lastSeen;

  @BoolFromAnyConverter()
  final bool online;

  @JsonKey(defaultValue: <PrinterItem>[])
  final List<PrinterItem> printers;

  @JsonKey(name: 'printer_count')
  final int printerCount;

  const AgentWithPrinters({
    required this.agentId,
    required this.name,
    required this.location,
    required this.ip,
    required this.lastSeen,
    required this.online,
    required this.printers,
    required this.printerCount,
  });

  factory AgentWithPrinters.fromJson(Map<String, dynamic> json) =>
      _$AgentWithPrintersFromJson(json);

  Map<String, dynamic> toJson() => _$AgentWithPrintersToJson(this);
}

// ✅ PrinterItem: manual fromJson/toJson karena defaultValue tidak support object literal
class PrinterItem {
  final int id;
  final String printerKey;
  final String displayName;
  final PrinterMeta meta;

  // New API fields (direct from /api/agent/me)
  final String name;
  final String type;
  final bool? ready;
  final bool? connected;

  const PrinterItem({
    required this.id,
    required this.printerKey,
    required this.displayName,
    required this.meta,
    this.name = '',
    this.type = '',
    this.ready,
    this.connected,
  });

  factory PrinterItem.fromJson(Map<String, dynamic> json) {
    return PrinterItem(
      id: _parseInt(json['id']) ?? 0,
      printerKey: (json['printer_key'] ?? '').toString(),
      displayName: (json['display_name'] ?? '').toString(),
      meta: json['meta'] is Map<String, dynamic>
          ? PrinterMeta.fromJson(json['meta'] as Map<String, dynamic>)
          : const PrinterMeta(port: '', driver: ''),
      name: (json['name'] ?? '').toString(),
      type: (json['type'] ?? '').toString(),
      ready: _parseBool(json['ready']),
      connected: _parseBool(json['connected']),
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'printer_key': printerKey,
    'display_name': displayName,
    'meta': meta.toJson(),
    'name': name,
    'type': type,
    'ready': ready,
    'connected': connected,
  };

  /// Check if printer is available for printing
  bool get isOnline {
    if (ready != null || connected != null) {
      return ready == true && connected == true;
    }
    if (meta.workOnline == true) return true;
    if (meta.workOffline == true) return false;
    return false;
  }

  /// Get display name - works with both old and new API format
  String get display {
    if (displayName.isNotEmpty) return displayName;
    if (name.isNotEmpty) return name;
    return printerKey;
  }

  // =====================
  // Internal helpers
  // =====================
  static int? _parseInt(dynamic v) {
    if (v == null) return null;
    if (v is int) return v;
    if (v is double) return v.toInt();
    if (v is num) return v.toInt();
    return int.tryParse(v.toString().trim());
  }

  static bool? _parseBool(dynamic v) {
    if (v == null) return null;
    if (v is bool) return v;
    if (v is int) return v == 1;
    final s = v.toString().trim().toLowerCase();
    if (s == 'true' || s == '1') return true;
    if (s == 'false' || s == '0') return false;
    return null;
  }
}

@JsonSerializable()
class PrinterMeta {
  @JsonKey(defaultValue: '')
  final String port;

  @JsonKey(defaultValue: '')
  final String driver;

  @JsonKey(name: 'work_online')
  @BoolFromAnyConverter()
  final bool? workOnline;

  @JsonKey(name: 'work_offline')
  @BoolFromAnyConverter()
  final bool? workOffline;

  static const PrinterMeta empty = PrinterMeta(port: '', driver: '');

  const PrinterMeta({
    required this.port,
    required this.driver,
    this.workOnline,
    this.workOffline,
  });

  factory PrinterMeta.fromJson(Map<String, dynamic> json) =>
      _$PrinterMetaFromJson(json);

  Map<String, dynamic> toJson() => _$PrinterMetaToJson(this);
}

/// Model for new API: GET /api/agent/me
@JsonSerializable(explicitToJson: true)
class AgentInfo {
  final String id;

  @JsonKey(name: 'name', defaultValue: '')
  final String name;

  @JsonKey(name: 'user_id')
  final String? userId;

  @JsonKey(defaultValue: '')
  final String hostname;

  @JsonKey(name: 'token_id')
  final String? tokenId;

  @JsonKey(name: 'ip_address')
  final String? ipAddress;

  @JsonKey(defaultValue: '')
  final String platform;

  @JsonKey(name: 'agent_version')
  final String? agentVersion;

  @JsonKey(defaultValue: <PrinterItem>[])
  final List<PrinterItem> printers;

  @JsonKey(name: 'default_printer')
  final String? defaultPrinter;

  @JsonKey(defaultValue: '')
  final String status;

  @JsonKey(name: 'last_seen')
  final int? lastSeen;

  @JsonKey(name: 'jobs_today')
  final int? jobsToday;

  @JsonKey(name: 'created_at')
  final int? createdAt;

  final bool online;

  @JsonKey(defaultValue: '')
  final String detectedBy;

  const AgentInfo({
    required this.id,
    required this.name,
    this.userId,
    required this.hostname,
    this.tokenId,
    this.ipAddress,
    required this.platform,
    this.agentVersion,
    required this.printers,
    this.defaultPrinter,
    required this.status,
    this.lastSeen,
    this.jobsToday,
    this.createdAt,
    required this.online,
    required this.detectedBy,
  });

  factory AgentInfo.fromJson(Map<String, dynamic> json) =>
      _$AgentInfoFromJson(json);

  Map<String, dynamic> toJson() => _$AgentInfoToJson(this);
}
