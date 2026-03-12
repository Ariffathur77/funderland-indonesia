// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'agents.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

AgentsResponse _$AgentsResponseFromJson(Map<String, dynamic> json) =>
    AgentsResponse(
      ok: json['ok'] as bool,
      agents:
          (json['agents'] as List<dynamic>?)
              ?.map((e) => AgentItem.fromJson(e as Map<String, dynamic>))
              .toList() ??
          [],
    );

Map<String, dynamic> _$AgentsResponseToJson(AgentsResponse instance) =>
    <String, dynamic>{
      'ok': instance.ok,
      'agents': instance.agents.map((e) => e.toJson()).toList(),
    };

AgentItem _$AgentItemFromJson(Map<String, dynamic> json) => AgentItem(
  agentId: json['agent_id'] as String? ?? '',
  name: json['name'] as String? ?? '',
  location: json['location'] as String? ?? '',
  ip: json['ip'] as String? ?? '',
  lastSeen: const IntFromAnyConverter().fromJson(json['last_seen']),
  online: const BoolFromAnyConverter().fromJson(json['online']),
);

Map<String, dynamic> _$AgentItemToJson(AgentItem instance) => <String, dynamic>{
  'agent_id': instance.agentId,
  'name': instance.name,
  'location': instance.location,
  'ip': instance.ip,
  'last_seen': const IntFromAnyConverter().toJson(instance.lastSeen),
  'online': const BoolFromAnyConverter().toJson(instance.online),
};
