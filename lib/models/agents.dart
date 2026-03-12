import 'package:json_annotation/json_annotation.dart';
import 'json_converters.dart';

part 'agents.g.dart';

@JsonSerializable(explicitToJson: true)
class AgentsResponse {
  final bool ok;

  @JsonKey(defaultValue: <AgentItem>[], name: 'agents')
  final List<AgentItem> agents;

  const AgentsResponse({required this.ok, required this.agents});

  factory AgentsResponse.fromJson(Map<String, dynamic> json) =>
      _$AgentsResponseFromJson(json);

  Map<String, dynamic> toJson() => _$AgentsResponseToJson(this);
}

@JsonSerializable()
class AgentItem {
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

  const AgentItem({
    required this.agentId,
    required this.name,
    required this.location,
    required this.ip,
    required this.lastSeen,
    required this.online,
  });

  factory AgentItem.fromJson(Map<String, dynamic> json) =>
      _$AgentItemFromJson(json);

  Map<String, dynamic> toJson() => _$AgentItemToJson(this);
}
