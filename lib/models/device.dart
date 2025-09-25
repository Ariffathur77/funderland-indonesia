// di file: lib/models/device.dart

import 'package:equatable/equatable.dart';
import 'package:json_annotation/json_annotation.dart';

part 'device.g.dart';

@JsonSerializable()
class Device extends Equatable {
  final int id;
  final String name;
  final String? description;

  // Pastikan field ini ada dan BUKAN nullable (tidak ada tanda tanya '?')
  @JsonKey(name: 'api_key')
  final String apiKey;

  // Pastikan field ini ada dan tipenya DateTime
  @JsonKey(name: 'created_at')
  final DateTime createdAt;

  const Device({
    required this.id,
    required this.name,
    this.description,
    required this.apiKey,
    required this.createdAt,
  });

  factory Device.fromJson(Map<String, dynamic> json) => _$DeviceFromJson(json);
  Map<String, dynamic> toJson() => _$DeviceToJson(this);

  @override
  List<Object?> get props => [id, name, description, apiKey, createdAt];
}
