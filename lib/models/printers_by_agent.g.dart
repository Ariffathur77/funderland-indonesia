// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'printers_by_agent.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

PrintersByAgentResponse _$PrintersByAgentResponseFromJson(
  Map<String, dynamic> json,
) => PrintersByAgentResponse(
  ok: json['ok'] as bool,
  totalAgents: (json['total_agents'] as num).toInt(),
  totalPrinters: (json['total_printers'] as num).toInt(),
  agents:
      (json['agents'] as List<dynamic>?)
          ?.map((e) => AgentWithPrinters.fromJson(e as Map<String, dynamic>))
          .toList() ??
      [],
);

Map<String, dynamic> _$PrintersByAgentResponseToJson(
  PrintersByAgentResponse instance,
) => <String, dynamic>{
  'ok': instance.ok,
  'total_agents': instance.totalAgents,
  'total_printers': instance.totalPrinters,
  'agents': instance.agents.map((e) => e.toJson()).toList(),
};

AgentWithPrinters _$AgentWithPrintersFromJson(Map<String, dynamic> json) =>
    AgentWithPrinters(
      agentId: json['agent_id'] as String? ?? '',
      name: json['name'] as String? ?? '',
      location: json['location'] as String? ?? '',
      ip: json['ip'] as String? ?? '',
      lastSeen: const IntFromAnyConverter().fromJson(json['last_seen']),
      online: const BoolFromAnyConverter().fromJson(json['online']),
      printers:
          (json['printers'] as List<dynamic>?)
              ?.map((e) => PrinterItem.fromJson(e as Map<String, dynamic>))
              .toList() ??
          [],
      printerCount: (json['printer_count'] as num).toInt(),
    );

Map<String, dynamic> _$AgentWithPrintersToJson(AgentWithPrinters instance) =>
    <String, dynamic>{
      'agent_id': instance.agentId,
      'name': instance.name,
      'location': instance.location,
      'ip': instance.ip,
      'last_seen': const IntFromAnyConverter().toJson(instance.lastSeen),
      'online': const BoolFromAnyConverter().toJson(instance.online),
      'printers': instance.printers.map((e) => e.toJson()).toList(),
      'printer_count': instance.printerCount,
    };

PrinterItem _$PrinterItemFromJson(Map<String, dynamic> json) => PrinterItem(
  id: (json['id'] as num).toInt(),
  printerKey: json['printer_key'] as String? ?? '',
  displayName: json['display_name'] as String? ?? '',
  meta: json['meta'] == null
      ? const PrinterMeta(port: '', driver: '')
      : PrinterMeta.fromJson(json['meta'] as Map<String, dynamic>),
  name: json['name'] as String? ?? '',
  type: json['type'] as String? ?? '',
  ready: const BoolFromAnyConverter().fromJson(json['ready']),
  connected: const BoolFromAnyConverter().fromJson(json['connected']),
);

Map<String, dynamic> _$PrinterItemToJson(PrinterItem instance) =>
    <String, dynamic>{
      'id': instance.id,
      'printer_key': instance.printerKey,
      'display_name': instance.displayName,
      'meta': instance.meta,
      'name': instance.name,
      'type': instance.type,
      'ready': _$JsonConverterToJson<Object?, bool>(
        instance.ready,
        const BoolFromAnyConverter().toJson,
      ),
      'connected': _$JsonConverterToJson<Object?, bool>(
        instance.connected,
        const BoolFromAnyConverter().toJson,
      ),
    };

Json? _$JsonConverterToJson<Json, Value>(
  Value? value,
  Json? Function(Value value) toJson,
) => value == null ? null : toJson(value);

PrinterMeta _$PrinterMetaFromJson(Map<String, dynamic> json) => PrinterMeta(
  port: json['port'] as String? ?? '',
  driver: json['driver'] as String? ?? '',
  workOnline: const BoolFromAnyConverter().fromJson(json['work_online']),
  workOffline: const BoolFromAnyConverter().fromJson(json['work_offline']),
);

Map<String, dynamic> _$PrinterMetaToJson(PrinterMeta instance) =>
    <String, dynamic>{
      'port': instance.port,
      'driver': instance.driver,
      'work_online': _$JsonConverterToJson<Object?, bool>(
        instance.workOnline,
        const BoolFromAnyConverter().toJson,
      ),
      'work_offline': _$JsonConverterToJson<Object?, bool>(
        instance.workOffline,
        const BoolFromAnyConverter().toJson,
      ),
    };

AgentInfo _$AgentInfoFromJson(Map<String, dynamic> json) => AgentInfo(
  id: json['id'] as String,
  name: json['name'] as String? ?? '',
  userId: json['user_id'] as String?,
  hostname: json['hostname'] as String? ?? '',
  tokenId: json['token_id'] as String?,
  ipAddress: json['ip_address'] as String?,
  platform: json['platform'] as String? ?? '',
  agentVersion: json['agent_version'] as String?,
  printers:
      (json['printers'] as List<dynamic>?)
          ?.map((e) => PrinterItem.fromJson(e as Map<String, dynamic>))
          .toList() ??
      [],
  defaultPrinter: json['default_printer'] as String?,
  status: json['status'] as String? ?? '',
  lastSeen: (json['last_seen'] as num?)?.toInt(),
  jobsToday: (json['jobs_today'] as num?)?.toInt(),
  createdAt: (json['created_at'] as num?)?.toInt(),
  online: json['online'] as bool,
  detectedBy: json['detectedBy'] as String? ?? '',
);

Map<String, dynamic> _$AgentInfoToJson(AgentInfo instance) => <String, dynamic>{
  'id': instance.id,
  'name': instance.name,
  'user_id': instance.userId,
  'hostname': instance.hostname,
  'token_id': instance.tokenId,
  'ip_address': instance.ipAddress,
  'platform': instance.platform,
  'agent_version': instance.agentVersion,
  'printers': instance.printers.map((e) => e.toJson()).toList(),
  'default_printer': instance.defaultPrinter,
  'status': instance.status,
  'last_seen': instance.lastSeen,
  'jobs_today': instance.jobsToday,
  'created_at': instance.createdAt,
  'online': instance.online,
  'detectedBy': instance.detectedBy,
};
